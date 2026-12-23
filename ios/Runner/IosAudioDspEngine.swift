import AudioToolbox
import AVFoundation
import Foundation

/// Native iOS audio playback engine built on `AVAudioEngine` providing:
/// - Variable-speed playback (`AVAudioUnitTimePitch`, 0.5x–3.0x)
/// - 5-band parametric equalizer (`AVAudioUnitEQ`)
/// - Loudness normalization & soft-limited volume boost
///   (`AVAudioUnitEffect` with `kAudioUnitSubType_DynamicsProcessor`)
/// - Real-time RMS silence-detection tap on `mainMixerNode` for Skip Silence parity
final class IosAudioDspEngine {
  private static let bandFrequenciesHz: [Float] = [60, 230, 910, 3600, 14000]
  private static let silenceEnterThresholdDb: Float = -38.0
  private static let silenceExitThresholdDb: Float = -34.0
  private static let silenceMinDurationSec: Double = 0.25
  private static let maxSkipSilenceRate: Float = 4.0
  private static let skipSilenceMultiplier: Float = 2.5

  private let engine = AVAudioEngine()
  private let playerNode = AVAudioPlayerNode()
  private let timePitch = AVAudioUnitTimePitch()
  private let equalizer = AVAudioUnitEQ(numberOfBands: 5)
  private let dynamicsProcessor = AVAudioUnitEffect(
    audioComponentDescription: AudioComponentDescription(
      componentType: kAudioUnitType_Effect,
      componentSubType: kAudioUnitSubType_DynamicsProcessor,
      componentManufacturer: kAudioUnitManufacturer_Apple,
      componentFlags: 0,
      componentFlagsMask: 0
    )
  )

  private let stateQueue = DispatchQueue(label: "com.shcworks.shelfplus.ios_dsp_engine")
  private var positionTimer: DispatchSourceTimer?
  private var downloadTask: URLSessionDownloadTask?
  private var tempDownloadedFileUrl: URL?

  private var audioFile: AVAudioFile?
  private var sampleRate: Double = 44100.0
  private var totalFrames: AVAudioFramePosition = 0
  private var seekOffsetFrame: AVAudioFramePosition = 0
  private var pausedFramePosition: AVAudioFramePosition = 0
  private var scheduleGeneration: Int = 0
  private var loadGeneration: Int = 0

  private let tapLock = NSLock()
  private var tapSkipSilence: Bool = false
  private var tapIsPlaying: Bool = false

  private var status: IosAudioPlaybackStatus = .idle
  private var isPlaying: Bool = false
  private var baseSpeed: Float = 1.0
  private var skipSilenceEnabled: Bool = false
  private var isAcceleratingSilence: Bool = false
  private var consecutiveSilenceSec: Double = 0.0
  private var outputVolume: Float = 1.0
  private var tapInstalled: Bool = false
  private var graphConfigured: Bool = false

  private let onSnapshot: (IosAudioPlaybackSnapshot) -> Void
  private let onCompleted: () -> Void

  init(
    onSnapshot: @escaping (IosAudioPlaybackSnapshot) -> Void,
    onCompleted: @escaping () -> Void
  ) {
    self.onSnapshot = onSnapshot
    self.onCompleted = onCompleted
    configureGraph()
    registerNotifications()
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
    downloadTask?.cancel()
    downloadTask = nil
    stopTimer()
    removeSilenceTap()
    engine.stop()
    cleanupTempFile()
  }

  private func configureGraph() {
    guard !graphConfigured else { return }
    graphConfigured = true

    engine.attach(playerNode)
    engine.attach(timePitch)
    engine.attach(equalizer)
    engine.attach(dynamicsProcessor)

    for (index, freq) in Self.bandFrequenciesHz.enumerated() {
      let band = equalizer.bands[index]
      band.filterType = .parametric
      band.frequency = freq
      band.bandwidth = 1.0
      band.gain = 0.0
      band.bypass = true
    }
    equalizer.bypass = true
    dynamicsProcessor.bypass = true

    engine.connect(playerNode, to: timePitch, format: nil)
    engine.connect(timePitch, to: equalizer, format: nil)
    engine.connect(equalizer, to: dynamicsProcessor, format: nil)
    engine.connect(dynamicsProcessor, to: engine.mainMixerNode, format: nil)
  }

  private func registerNotifications() {
    let center = NotificationCenter.default
    center.addObserver(
      self,
      selector: #selector(handleConfigurationChange(_:)),
      name: .AVAudioEngineConfigurationChange,
      object: engine
    )
    center.addObserver(
      self,
      selector: #selector(handleAudioInterruption(_:)),
      name: AVAudioSession.interruptionNotification,
      object: AVAudioSession.sharedInstance()
    )
    center.addObserver(
      self,
      selector: #selector(handleRouteChange(_:)),
      name: AVAudioSession.routeChangeNotification,
      object: AVAudioSession.sharedInstance()
    )
  }

  private func syncTapFlags() {
    tapLock.lock()
    tapSkipSilence = skipSilenceEnabled
    tapIsPlaying = isPlaying
    tapLock.unlock()
  }

  @objc private func handleConfigurationChange(_ notification: Notification) {
    stateQueue.async { [weak self] in
      guard let self else { return }
      let wasPlaying = self.isPlaying
      let currentFrame = self.currentFramePosition()
      self.removeSilenceTap()
      self.seekOffsetFrame = currentFrame
      self.pausedFramePosition = currentFrame
      self.installSilenceTapIfNeeded()
      if wasPlaying {
        do {
          if !self.engine.isRunning {
            self.engine.prepare()
            try self.engine.start()
          }
          self.scheduleFromCurrentOffset()
          self.playerNode.play()
        } catch {
          self.isPlaying = false
          self.syncTapFlags()
          self.stopTimer()
          self.emitSnapshot()
        }
      }
    }
  }

  @objc private func handleAudioInterruption(_ notification: Notification) {
    guard let info = notification.userInfo,
          let typeRaw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
          let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else {
      return
    }
    if type == .began {
      pause()
    }
  }

  @objc private func handleRouteChange(_ notification: Notification) {
    guard let info = notification.userInfo,
          let reasonRaw = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
          let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else {
      return
    }
    if reason == .oldDeviceUnavailable {
      pause()
    }
  }

  private func activateAudioSession() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .spokenAudio, options: [])
    try? session.setActive(true)
  }

  func loadTrack(
    request: IosAudioTrackRequest,
    completion: @escaping (Result<Void, Error>) -> Void
  ) {
    stateQueue.async { [weak self] in
      guard let self else {
        completion(.success(()))
        return
      }
      self.stopInternal(emitIdle: false)
      let expectedLoadGen = self.loadGeneration
      self.status = .loading
      self.baseSpeed = Float(min(max(request.speed, 0.5), 3.0))
      self.skipSilenceEnabled = request.skipSilence
      self.syncTapFlags()
      self.outputVolume = Float(min(max(request.volume, 0.0), 1.0))
      self.applyDspInternal(request.dspConfig)
      self.timePitch.rate = self.baseSpeed
      self.engine.mainMixerNode.outputVolume = self.outputVolume
      self.emitSnapshot()

      guard let url = URL(string: request.uri) else {
        self.failLoad(message: "Invalid audio URI: \(request.uri)", completion: completion)
        return
      }

      if url.isFileURL {
        self.openAudioFile(
          url: url,
          initialPositionSec: request.initialPositionSec,
          completion: completion
        )
        return
      }

      var urlRequest = URLRequest(url: url)
      for (key, value) in request.headers {
        urlRequest.setValue(value, forHTTPHeaderField: key)
      }

      let task = URLSession.shared.downloadTask(with: urlRequest) { [weak self] tempUrl, response, error in
        if let error {
          guard let self else {
            completion(.success(()))
            return
          }
          self.stateQueue.async {
            guard self.loadGeneration == expectedLoadGen else {
              completion(.success(()))
              return
            }
            self.failLoad(message: error.localizedDescription, completion: completion)
          }
          return
        }

        if let httpResponse = response as? HTTPURLResponse,
           !(200..<300).contains(httpResponse.statusCode) {
          guard let self else {
            completion(.success(()))
            return
          }
          let statusCode = httpResponse.statusCode
          self.stateQueue.async {
            guard self.loadGeneration == expectedLoadGen else {
              completion(.success(()))
              return
            }
            self.failLoad(message: "HTTP \(statusCode)", completion: completion)
          }
          return
        }

        guard let tempUrl else {
          guard let self else {
            completion(.success(()))
            return
          }
          self.stateQueue.async {
            guard self.loadGeneration == expectedLoadGen else {
              completion(.success(()))
              return
            }
            self.failLoad(message: "Empty download response", completion: completion)
          }
          return
        }

        guard let strongSelf = self else {
          completion(.success(()))
          return
        }

        // Move synchronously before returning from the URLSession completion
        // handler, as URLSession deletes `tempUrl` immediately on return.
        let ext = url.pathExtension.isEmpty ? "m4a" : url.pathExtension
        let cachedUrl = FileManager.default.temporaryDirectory
          .appendingPathComponent("shelf_dsp_\(UUID().uuidString).\(ext)")
        do {
          try FileManager.default.moveItem(at: tempUrl, to: cachedUrl)
        } catch {
          let moveError = error.localizedDescription
          strongSelf.stateQueue.async {
            guard strongSelf.loadGeneration == expectedLoadGen else {
              completion(.success(()))
              return
            }
            strongSelf.failLoad(message: moveError, completion: completion)
          }
          return
        }

        strongSelf.stateQueue.async { [weak strongSelf] in
          guard let strongSelf, strongSelf.loadGeneration == expectedLoadGen else {
            try? FileManager.default.removeItem(at: cachedUrl)
            completion(.success(()))
            return
          }
          strongSelf.tempDownloadedFileUrl = cachedUrl
          strongSelf.openAudioFile(
            url: cachedUrl,
            initialPositionSec: request.initialPositionSec,
            completion: completion
          )
        }
      }
      self.downloadTask = task
      task.resume()
    }
  }

  private func openAudioFile(
    url: URL,
    initialPositionSec: Double,
    completion: @escaping (Result<Void, Error>) -> Void
  ) {
    do {
      let file = try AVAudioFile(forReading: url)
      audioFile = file
      sampleRate = file.processingFormat.sampleRate > 0 ? file.processingFormat.sampleRate : 44100.0
      totalFrames = file.length
      let clampedSec = max(0.0, min(initialPositionSec, durationSeconds()))
      seekOffsetFrame = AVAudioFramePosition(clampedSec * sampleRate)
      pausedFramePosition = seekOffsetFrame

      if engine.isRunning {
        removeSilenceTap()
        engine.stop()
      }
      activateAudioSession()
      engine.disconnectNodeOutput(playerNode)
      engine.connect(playerNode, to: timePitch, format: file.processingFormat)
      installSilenceTapIfNeeded()

      engine.prepare()
      try engine.start()

      scheduleFromCurrentOffset()
      if status != .completed {
        status = .ready
        isPlaying = false
        emitSnapshot()
      }
      completion(.success(()))
    } catch {
      failLoad(message: error.localizedDescription, completion: completion)
    }
  }

  private func failLoad(
    message: String,
    completion: @escaping (Result<Void, Error>) -> Void
  ) {
    status = .error
    isPlaying = false
    emitSnapshot(errorMessage: message)
    completion(.failure(AudioDspPigeonError(code: "load_failed", message: message, details: nil)))
  }

  func play() {
    stateQueue.async { [weak self] in
      self?.playInternal()
    }
  }

  private func playInternal() {
    guard audioFile != nil else { return }
    if !engine.isRunning {
      engine.prepare()
      try? engine.start()
    }
    if !playerNode.isPlaying {
      playerNode.play()
    }
    isPlaying = true
    syncTapFlags()
    status = .ready
    startTimer()
    emitSnapshot()
  }

  func pause() {
    stateQueue.async { [weak self] in
      self?.pauseInternal()
    }
  }

  private func pauseInternal() {
    guard audioFile != nil else { return }
    pausedFramePosition = currentFramePosition()
    playerNode.pause()
    isPlaying = false
    syncTapFlags()
    consecutiveSilenceSec = 0.0
    isAcceleratingSilence = false
    timePitch.rate = baseSpeed
    stopTimer()
    emitSnapshot()
  }

  func stop() {
    stateQueue.async { [weak self] in
      self?.stopInternal(emitIdle: true)
    }
  }

  private func stopInternal(emitIdle: Bool) {
    loadGeneration += 1
    downloadTask?.cancel()
    downloadTask = nil
    scheduleGeneration += 1
    stopTimer()
    playerNode.stop()
    audioFile = nil
    totalFrames = 0
    seekOffsetFrame = 0
    pausedFramePosition = 0
    isPlaying = false
    syncTapFlags()
    consecutiveSilenceSec = 0.0
    isAcceleratingSilence = false
    timePitch.rate = baseSpeed
    cleanupTempFile()
    if emitIdle {
      status = .idle
      emitSnapshot()
    }
  }

  func seek(positionSec: Double) {
    stateQueue.async { [weak self] in
      guard let self, self.audioFile != nil else { return }
      let wasPlaying = self.isPlaying
      let clamped = max(0.0, min(positionSec, self.durationSeconds()))
      self.seekOffsetFrame = AVAudioFramePosition(clamped * self.sampleRate)
      self.pausedFramePosition = self.seekOffsetFrame
      self.consecutiveSilenceSec = 0.0
      self.isAcceleratingSilence = false
      self.timePitch.rate = self.baseSpeed
      self.scheduleFromCurrentOffset()
      if wasPlaying {
        if !self.engine.isRunning {
          try? self.engine.start()
        }
        self.playerNode.play()
        self.isPlaying = true
        self.syncTapFlags()
      }
      self.emitSnapshot()
    }
  }

  func setSpeed(_ speed: Double) {
    stateQueue.async { [weak self] in
      guard let self else { return }
      self.baseSpeed = Float(min(max(speed, 0.5), 3.0))
      if !self.isAcceleratingSilence {
        self.timePitch.rate = self.baseSpeed
      }
    }
  }

  func setVolume(_ volume: Double) {
    stateQueue.async { [weak self] in
      guard let self else { return }
      self.outputVolume = Float(min(max(volume, 0.0), 1.0))
      self.engine.mainMixerNode.outputVolume = self.outputVolume
    }
  }

  func setSkipSilence(_ enabled: Bool) {
    stateQueue.async { [weak self] in
      guard let self else { return }
      self.skipSilenceEnabled = enabled
      self.syncTapFlags()
      if !enabled {
        self.consecutiveSilenceSec = 0.0
        self.isAcceleratingSilence = false
        self.timePitch.rate = self.baseSpeed
      }
    }
  }

  func setDspConfig(_ config: IosAudioDspConfig) {
    stateQueue.async { [weak self] in
      self?.applyDspInternal(config)
    }
  }

  private func applyDspInternal(_ config: IosAudioDspConfig) {
    let gains = config.bandGainsDb
    for i in 0..<equalizer.bands.count {
      let gain = i < gains.count ? Float(min(max(gains[i], -12.0), 12.0)) : 0.0
      equalizer.bands[i].gain = gain
      equalizer.bands[i].bypass = !config.equalizerEnabled
    }
    equalizer.bypass = !config.equalizerEnabled

    let boostDb = Float(min(max(config.volumeBoostDb, 0.0), 12.0))
    let audioUnit = dynamicsProcessor.audioUnit
    if config.loudnessNormalization {
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_Threshold, kAudioUnitScope_Global, 0, -24.0, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_HeadRoom, kAudioUnitScope_Global, 0, 5.0, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_ExpansionRatio, kAudioUnitScope_Global, 0, 2.0, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_AttackTime, kAudioUnitScope_Global, 0, 0.005, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_ReleaseTime, kAudioUnitScope_Global, 0, 0.15, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_OverallGain, kAudioUnitScope_Global, 0, min(boostDb + 3.0, 12.0), 0)
      dynamicsProcessor.bypass = false
    } else if boostDb > 0.0 {
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_Threshold, kAudioUnitScope_Global, 0, -3.0, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_HeadRoom, kAudioUnitScope_Global, 0, 3.0, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_ExpansionRatio, kAudioUnitScope_Global, 0, 1.0, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_AttackTime, kAudioUnitScope_Global, 0, 0.001, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_ReleaseTime, kAudioUnitScope_Global, 0, 0.05, 0)
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_OverallGain, kAudioUnitScope_Global, 0, boostDb, 0)
      dynamicsProcessor.bypass = false
    } else {
      AudioUnitSetParameter(audioUnit, kDynamicsProcessorParam_OverallGain, kAudioUnitScope_Global, 0, 0.0, 0)
      dynamicsProcessor.bypass = true
    }
  }

  private func scheduleFromCurrentOffset() {
    guard let file = audioFile else { return }
    scheduleGeneration += 1
    let expectedGeneration = scheduleGeneration
    playerNode.stop()

    let startFrame = max(0, min(seekOffsetFrame, totalFrames))
    let remaining = totalFrames - startFrame
    guard remaining > 0 else {
      status = .completed
      isPlaying = false
      stopTimer()
      emitSnapshot()
      DispatchQueue.main.async { [weak self] in
        self?.onCompleted()
      }
      return
    }

    let maxChunkFrames = Int64(UInt32.max)
    let chunkFrames = min(remaining, maxChunkFrames)
    let nextStartFrame = startFrame + chunkFrames
    let isFinalChunk = nextStartFrame >= totalFrames

    playerNode.scheduleSegment(
      file,
      startingFrame: startFrame,
      frameCount: AVAudioFrameCount(chunkFrames),
      at: nil,
      completionCallbackType: .dataPlayedBack
    ) { [weak self] _ in
      guard let self else { return }
      self.stateQueue.async {
        guard self.scheduleGeneration == expectedGeneration, self.isPlaying else {
          return
        }
        if !isFinalChunk {
          self.seekOffsetFrame = nextStartFrame
          self.pausedFramePosition = nextStartFrame
          self.scheduleFromCurrentOffset()
          self.playerNode.play()
          return
        }
        self.seekOffsetFrame = self.totalFrames
        self.pausedFramePosition = self.totalFrames
        self.isPlaying = false
        self.syncTapFlags()
        self.status = .completed
        self.stopTimer()
        self.emitSnapshot()
        DispatchQueue.main.async {
          self.onCompleted()
        }
      }
    }
  }

  private func installSilenceTapIfNeeded() {
    guard !tapInstalled else { return }
    let mixer = engine.mainMixerNode
    let format = mixer.outputFormat(forBus: 0)
    guard format.sampleRate > 0 && format.channelCount > 0 else { return }
    tapInstalled = true
    mixer.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
      self?.processSilenceBuffer(buffer)
    }
  }

  private func removeSilenceTap() {
    guard tapInstalled else { return }
    tapInstalled = false
    engine.mainMixerNode.removeTap(onBus: 0)
  }

  private func processSilenceBuffer(_ buffer: AVAudioPCMBuffer) {
    tapLock.lock()
    let shouldCheck = tapSkipSilence && tapIsPlaying
    tapLock.unlock()
    guard shouldCheck else { return }
    guard let channelData = buffer.floatChannelData else { return }
    let frameLength = Int(buffer.frameLength)
    let channelCount = Int(buffer.format.channelCount)
    guard frameLength > 0, channelCount > 0 else { return }

    var sumSquares: Float = 0.0
    for ch in 0..<channelCount {
      let samples = channelData[ch]
      for i in 0..<frameLength {
        let s = samples[i]
        sumSquares += s * s
      }
    }
    let rms = sqrt(sumSquares / Float(frameLength * channelCount))
    let rmsDb = 20.0 * log10(max(rms, 1e-7))
    let bufferDurationSec = Double(frameLength) / max(buffer.format.sampleRate, 1.0)

    stateQueue.async { [weak self] in
      guard let self, self.skipSilenceEnabled, self.isPlaying else { return }
      if rmsDb < Self.silenceEnterThresholdDb {
        self.consecutiveSilenceSec += bufferDurationSec
        if !self.isAcceleratingSilence,
          self.consecutiveSilenceSec >= Self.silenceMinDurationSec
        {
          self.isAcceleratingSilence = true
          self.timePitch.rate = min(
            self.baseSpeed * Self.skipSilenceMultiplier,
            Self.maxSkipSilenceRate
          )
        }
      } else if rmsDb > Self.silenceExitThresholdDb {
        self.consecutiveSilenceSec = 0.0
        if self.isAcceleratingSilence {
          self.isAcceleratingSilence = false
          self.timePitch.rate = self.baseSpeed
        }
      }
    }
  }

  private func currentFramePosition() -> AVAudioFramePosition {
    guard playerNode.isPlaying,
      let nodeTime = playerNode.lastRenderTime,
      let playerTime = playerNode.playerTime(forNodeTime: nodeTime)
    else {
      return pausedFramePosition
    }
    return min(totalFrames, max(0, seekOffsetFrame + playerTime.sampleTime))
  }

  private func durationSeconds() -> Double {
    guard sampleRate > 0 else { return 0.0 }
    return Double(totalFrames) / sampleRate
  }

  private func startTimer() {
    stopTimer()
    let timer = DispatchSource.makeTimerSource(queue: stateQueue)
    timer.schedule(deadline: .now() + .milliseconds(250), repeating: .milliseconds(250))
    timer.setEventHandler { [weak self] in
      self?.emitSnapshot()
    }
    positionTimer = timer
    timer.resume()
  }

  private func stopTimer() {
    positionTimer?.cancel()
    positionTimer = nil
  }

  private func emitSnapshot(errorMessage: String? = nil) {
    let posSec = sampleRate > 0 ? Double(currentFramePosition()) / sampleRate : 0.0
    let snapshot = IosAudioPlaybackSnapshot(
      status: status,
      playing: isPlaying,
      positionSec: posSec,
      durationSec: durationSeconds(),
      errorMessage: errorMessage
    )
    DispatchQueue.main.async { [weak self] in
      self?.onSnapshot(snapshot)
    }
  }

  private func cleanupTempFile() {
    if let tempUrl = tempDownloadedFileUrl {
      try? FileManager.default.removeItem(at: tempUrl)
      tempDownloadedFileUrl = nil
    }
  }
}
