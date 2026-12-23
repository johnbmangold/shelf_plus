package com.shcworks.shelfplus.cast

import android.app.Activity
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.mediarouter.app.MediaRouteChooserDialog
import androidx.mediarouter.app.MediaRouteControllerDialog
import com.google.android.gms.cast.MediaInfo
import com.google.android.gms.cast.MediaLoadRequestData
import com.google.android.gms.cast.MediaMetadata
import com.google.android.gms.cast.MediaSeekOptions
import com.google.android.gms.cast.framework.CastContext
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.SessionManagerListener
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import com.google.android.gms.common.images.WebImage
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class CastHostApiImpl(
    private val activity: Activity,
    private val flutterApi: CastFlutterApi,
) : CastHostApi {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val mainScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var castContext: CastContext? = null
    private var currentSession: CastSession? = null

    private val progressListener = RemoteMediaClient.ProgressListener { progressMs, _ ->
        emitCurrentState(progressMs / 1000.0)
    }

    private val mediaCallback = object : RemoteMediaClient.Callback() {
        override fun onStatusUpdated() {
            emitCurrentState()
        }
    }

    private val sessionListener = object : SessionManagerListener<CastSession> {
        override fun onSessionStarting(session: CastSession) {
            emitSnapshot(CastConnectionStatus.CONNECTING, session.castDevice?.friendlyName, 0.0, false)
        }

        override fun onSessionStarted(session: CastSession, sessionId: String) {
            attachSession(session)
        }

        override fun onSessionStartFailed(session: CastSession, error: Int) {
            detachSession()
        }

        override fun onSessionEnding(session: CastSession) {}

        override fun onSessionEnded(session: CastSession, error: Int) {
            detachSession()
        }

        override fun onSessionResuming(session: CastSession, sessionId: String) {
            emitSnapshot(CastConnectionStatus.CONNECTING, session.castDevice?.friendlyName, 0.0, false)
        }

        override fun onSessionResumed(session: CastSession, wasSuspended: Boolean) {
            attachSession(session)
        }

        override fun onSessionResumeFailed(session: CastSession, error: Int) {
            detachSession()
        }

        override fun onSessionSuspended(session: CastSession, reason: Int) {
            emitCurrentState()
        }
    }

    init {
        try {
            val ctx = CastContext.getSharedInstance(activity.applicationContext)
            castContext = ctx
            ctx.sessionManager.addSessionManagerListener(sessionListener, CastSession::class.java)
            ctx.sessionManager.currentCastSession?.let { attachSession(it) }
        } catch (_: Throwable) {
            // Play Services Cast unavailable on this device/emulator.
        }
    }

    override fun showDevicePicker() {
        mainHandler.post {
            if (activity.isFinishing || activity.isDestroyed) return@post
            val ctx = castContext ?: return@post
            try {
                val active = ctx.sessionManager.currentCastSession
                if (active != null && active.isConnected) {
                    MediaRouteControllerDialog(activity).show()
                } else {
                    val dialog = MediaRouteChooserDialog(activity)
                    val selector = ctx.mergedSelector
                    if (selector != null) {
                        dialog.routeSelector = selector
                    }
                    dialog.show()
                }
            } catch (_: Throwable) {
            }
        }
    }

    override fun loadMedia(request: CastMediaRequest) {
        mainHandler.post {
            val client = currentSession?.remoteMediaClient ?: return@post
            val metadata = MediaMetadata(MediaMetadata.MEDIA_TYPE_AUDIOBOOK_CHAPTER).apply {
                putString(MediaMetadata.KEY_TITLE, request.title)
                putString(MediaMetadata.KEY_ARTIST, request.author)
                request.coverUrl?.takeIf { it.isNotEmpty() }?.let {
                    addImage(WebImage(Uri.parse(it)))
                }
            }
            val streamDurationMs = if (request.durationSec > 0.0) {
                (request.durationSec * 1000.0).toLong()
            } else {
                MediaInfo.UNKNOWN_DURATION
            }
            val mediaInfo = MediaInfo.Builder(request.streamUrl)
                .setStreamType(MediaInfo.STREAM_TYPE_BUFFERED)
                .setContentType(request.contentType)
                .setMetadata(metadata)
                .setStreamDuration(streamDurationMs)
                .build()
            val loadRequest = MediaLoadRequestData.Builder()
                .setMediaInfo(mediaInfo)
                .setAutoplay(true)
                .setCurrentTime((request.positionSec * 1000.0).toLong())
                .setPlaybackRate(request.playbackRate.coerceIn(0.5, 2.0))
                .build()
            client.load(loadRequest)
        }
    }

    override fun play() {
        mainHandler.post { currentSession?.remoteMediaClient?.play() }
    }

    override fun pause() {
        mainHandler.post { currentSession?.remoteMediaClient?.pause() }
    }

    override fun seek(positionSec: Double) {
        mainHandler.post {
            val options = MediaSeekOptions.Builder()
                .setPosition((positionSec * 1000.0).toLong())
                .build()
            currentSession?.remoteMediaClient?.seek(options)
        }
    }

    override fun setSpeed(speed: Double) {
        mainHandler.post {
            currentSession?.remoteMediaClient?.setPlaybackRate(speed.coerceIn(0.5, 2.0))
        }
    }

    override fun disconnect() {
        mainHandler.post {
            castContext?.sessionManager?.endCurrentSession(true)
        }
    }

    override fun getSessionState(): CastSessionSnapshot {
        val session = currentSession
        if (session == null || !session.isConnected) {
            return CastSessionSnapshot(
                status = CastConnectionStatus.DISCONNECTED,
                deviceName = null,
                positionSec = 0.0,
                isPlaying = false,
            )
        }
        val client = session.remoteMediaClient
        return CastSessionSnapshot(
            status = CastConnectionStatus.CONNECTED,
            deviceName = session.castDevice?.friendlyName,
            positionSec = (client?.approximateStreamPosition ?: 0L) / 1000.0,
            isPlaying = client?.isPlaying ?: false,
        )
    }

    fun dispose() {
        mainHandler.removeCallbacksAndMessages(null)
        currentSession?.remoteMediaClient?.let { client ->
            client.removeProgressListener(progressListener)
            client.unregisterCallback(mediaCallback)
        }
        currentSession = null
        castContext?.sessionManager?.removeSessionManagerListener(
            sessionListener,
            CastSession::class.java,
        )
        castContext = null
        mainScope.cancel()
    }

    private fun attachSession(session: CastSession) {
        currentSession?.remoteMediaClient?.let { prev ->
            prev.removeProgressListener(progressListener)
            prev.unregisterCallback(mediaCallback)
        }
        currentSession = session
        session.remoteMediaClient?.let { client ->
            client.addProgressListener(progressListener, 1000L)
            client.registerCallback(mediaCallback)
        }
        emitCurrentState()
    }

    private fun detachSession() {
        currentSession?.remoteMediaClient?.let { client ->
            client.removeProgressListener(progressListener)
            client.unregisterCallback(mediaCallback)
        }
        currentSession = null
        emitSnapshot(CastConnectionStatus.DISCONNECTED, null, 0.0, false)
    }

    private fun emitCurrentState(overridePositionSec: Double? = null) {
        val session = currentSession
        if (session == null || !session.isConnected) {
            emitSnapshot(CastConnectionStatus.DISCONNECTED, null, 0.0, false)
            return
        }
        val client = session.remoteMediaClient
        val pos = overridePositionSec ?: ((client?.approximateStreamPosition ?: 0L) / 1000.0)
        emitSnapshot(
            CastConnectionStatus.CONNECTED,
            session.castDevice?.friendlyName,
            pos,
            client?.isPlaying ?: false,
        )
    }

    private fun emitSnapshot(
        status: CastConnectionStatus,
        deviceName: String?,
        positionSec: Double,
        isPlaying: Boolean,
    ) {
        mainScope.launch {
            try {
                flutterApi.onSessionStateChanged(
                    CastSessionSnapshot(
                        status = status,
                        deviceName = deviceName,
                        positionSec = positionSec,
                        isPlaying = isPlaying,
                    ),
                )
            } catch (_: Throwable) {
            }
        }
    }
}
