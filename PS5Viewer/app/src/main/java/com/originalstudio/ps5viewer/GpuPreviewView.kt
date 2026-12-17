package com.originalstudio.ps5viewer

import android.content.Context
import android.graphics.SurfaceTexture
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.os.Handler
import android.os.Looper
import android.view.Surface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.util.concurrent.atomic.AtomicBoolean
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10

/**
 * Low-latency external-OES preview. UVC writes into the SurfaceTexture;
 * all texture updates and shader work stay on GLSurfaceView's GL thread.
 */
class GpuPreviewView(
    context: Context,
    private val onInputSurfaceReady: (Surface) -> Unit,
    private val onPreviewRate: (Long) -> Unit
) : GLSurfaceView(context), GLSurfaceView.Renderer, SurfaceTexture.OnFrameAvailableListener {
    @Volatile var inputSurface: Surface? = null
        private set
    private val main = Handler(Looper.getMainLooper())
    private val framePending = AtomicBoolean(false)
    private var surfaceTexture: SurfaceTexture? = null
    private var oesTexture = 0
    private var program = 0
    private var positionBuffer: FloatBuffer
    private var texCoordBuffer: FloatBuffer
    private var surfaceWidth = 1
    private var surfaceHeight = 1
    @Volatile private var videoWidth = 1920
    @Volatile private var videoHeight = 1080
    @Volatile private var sharpen = 0.18f
    @Volatile private var demoMode = true
    private val transform = FloatArray(16)
    private var lastRateTime = 0L
    private var renderedFrames = 0

    init {
        val positions = floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f)
        val coords = floatArrayOf(0f, 1f, 1f, 1f, 0f, 0f, 1f, 0f)
        positionBuffer = directBuffer(positions)
        texCoordBuffer = directBuffer(coords)
        setEGLContextClientVersion(2)
        setRenderer(this)
        renderMode = RENDERMODE_WHEN_DIRTY
        preserveEGLContextOnPause = true
        setBackgroundColor(android.graphics.Color.BLACK)
    }

    fun setVideoSize(width: Int, height: Int) {
        if (width > 0 && height > 0) {
            videoWidth = width
            videoHeight = height
            requestRender()
        }
    }

    fun setSharpening(enabled: Boolean) {
        sharpen = if (enabled) 0.18f else 0f
        requestRender()
    }

    fun setDemoMode(enabled: Boolean) {
        demoMode = enabled
        renderMode = if (enabled) RENDERMODE_CONTINUOUSLY else RENDERMODE_WHEN_DIRTY
        requestRender()
    }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        GLES20.glClearColor(0f, 0f, 0f, 1f)
        oesTexture = createExternalTexture()
        program = createProgram(VERTEX_SHADER, FRAGMENT_SHADER)
        surfaceTexture?.setOnFrameAvailableListener(null)
        inputSurface?.release()
        surfaceTexture?.release()
        val texture = SurfaceTexture(oesTexture)
        surfaceTexture = texture
        texture.setOnFrameAvailableListener(this)
        val surface = Surface(texture)
        inputSurface = surface
        main.post { onInputSurfaceReady(surface) }
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        surfaceWidth = width.coerceAtLeast(1)
        surfaceHeight = height.coerceAtLeast(1)
        GLES20.glViewport(0, 0, surfaceWidth, surfaceHeight)
    }

    override fun onDrawFrame(gl: GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
        val demo = demoMode
        if (!demo) {
            val texture = surfaceTexture ?: return
            if (framePending.compareAndSet(true, false)) {
                try {
                    texture.updateTexImage()
                    texture.getTransformMatrix(transform)
                } catch (_: RuntimeException) {
                    return
                }
            } else if (renderedFrames == 0) {
                return
            }
        }
        val videoAspect = videoWidth.toFloat() / videoHeight.coerceAtLeast(1)
        val viewAspect = surfaceWidth.toFloat() / surfaceHeight
        val viewportWidth: Int
        val viewportHeight: Int
        if (viewAspect > videoAspect) {
            viewportHeight = surfaceHeight
            viewportWidth = (surfaceHeight * videoAspect).toInt().coerceAtLeast(1)
        } else {
            viewportWidth = surfaceWidth
            viewportHeight = (surfaceWidth / videoAspect).toInt().coerceAtLeast(1)
        }
        GLES20.glViewport((surfaceWidth - viewportWidth) / 2, (surfaceHeight - viewportHeight) / 2,
            viewportWidth, viewportHeight)
        GLES20.glUseProgram(program)
        val position = GLES20.glGetAttribLocation(program, "aPosition")
        val texCoord = GLES20.glGetAttribLocation(program, "aTexCoord")
        positionBuffer.position(0)
        GLES20.glEnableVertexAttribArray(position)
        GLES20.glVertexAttribPointer(position, 2, GLES20.GL_FLOAT, false, 0, positionBuffer)
        texCoordBuffer.position(0)
        GLES20.glEnableVertexAttribArray(texCoord)
        GLES20.glVertexAttribPointer(texCoord, 2, GLES20.GL_FLOAT, false, 0, texCoordBuffer)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTexture)
        GLES20.glUniform1i(GLES20.glGetUniformLocation(program, "uTexture"), 0)
        GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(program, "uTexMatrix"), 1, false, transform, 0)
        GLES20.glUniform2f(GLES20.glGetUniformLocation(program, "uTexel"), 1f / videoWidth, 1f / videoHeight)
        GLES20.glUniform1f(GLES20.glGetUniformLocation(program, "uSharpen"), sharpen)
        GLES20.glUniform1f(GLES20.glGetUniformLocation(program, "uDemo"), if (demo) 1f else 0f)
        GLES20.glUniform1f(GLES20.glGetUniformLocation(program, "uTime"),
            android.os.SystemClock.elapsedRealtime() / 1000f)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
        GLES20.glDisableVertexAttribArray(position)
        GLES20.glDisableVertexAttribArray(texCoord)
        renderedFrames++
        val now = android.os.SystemClock.elapsedRealtime()
        if (lastRateTime == 0L) lastRateTime = now
        if (now - lastRateTime >= 1000L) {
            val rate = renderedFrames * 1000L / (now - lastRateTime)
            renderedFrames = 0
            lastRateTime = now
            main.post { onPreviewRate(rate) }
        }
    }

    override fun onFrameAvailable(surfaceTexture: SurfaceTexture?) {
        framePending.set(true)
        requestRender()
    }

    private fun createExternalTexture(): Int {
        val textures = IntArray(1)
        GLES20.glGenTextures(1, textures, 0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textures[0])
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)
        return textures[0]
    }

    private fun createProgram(vertex: String, fragment: String): Int {
        val vs = compileShader(GLES20.GL_VERTEX_SHADER, vertex)
        val fs = compileShader(GLES20.GL_FRAGMENT_SHADER, fragment)
        val result = GLES20.glCreateProgram()
        GLES20.glAttachShader(result, vs)
        GLES20.glAttachShader(result, fs)
        GLES20.glLinkProgram(result)
        val status = IntArray(1)
        GLES20.glGetProgramiv(result, GLES20.GL_LINK_STATUS, status, 0)
        if (status[0] == 0) {
            val message = GLES20.glGetProgramInfoLog(result)
            GLES20.glDeleteProgram(result)
            throw IllegalStateException("GPU preview shader link failed: $message")
        }
        GLES20.glDeleteShader(vs)
        GLES20.glDeleteShader(fs)
        return result
    }

    private fun compileShader(type: Int, source: String): Int {
        val shader = GLES20.glCreateShader(type)
        GLES20.glShaderSource(shader, source)
        GLES20.glCompileShader(shader)
        val status = IntArray(1)
        GLES20.glGetShaderiv(shader, GLES20.GL_COMPILE_STATUS, status, 0)
        if (status[0] == 0) {
            val message = GLES20.glGetShaderInfoLog(shader)
            GLES20.glDeleteShader(shader)
            throw IllegalStateException("GPU preview shader compile failed: $message")
        }
        return shader
    }

    private fun directBuffer(values: FloatArray): FloatBuffer =
        ByteBuffer.allocateDirect(values.size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer().apply { put(values); position(0) }

    companion object {
        private const val VERTEX_SHADER = """
            attribute vec4 aPosition;
            attribute vec2 aTexCoord;
            uniform mat4 uTexMatrix;
            varying vec2 vTexCoord;
            varying vec2 vUv;
            void main() {
                gl_Position = aPosition;
                vUv = aTexCoord;
                vTexCoord = (uTexMatrix * vec4(aTexCoord, 0.0, 1.0)).xy;
            }
        """
        private const val FRAGMENT_SHADER = """
            #extension GL_OES_EGL_image_external : require
            precision mediump float;
            uniform samplerExternalOES uTexture;
            uniform vec2 uTexel;
            uniform float uSharpen;
            uniform float uDemo;
            uniform float uTime;
            varying vec2 vTexCoord;
            varying vec2 vUv;

            float hash(float n) { return fract(sin(n) * 43758.5453123); }

            vec3 demoScene(vec2 uv, float time) {
                vec3 sky = mix(vec3(0.025, 0.055, 0.12), vec3(0.34, 0.12, 0.20),
                    smoothstep(0.05, 0.95, uv.y));
                float sun = 1.0 - smoothstep(0.035, 0.085,
                    length((uv - vec2(0.77, 0.72)) * vec2(1.0, 1.5)));
                sky += vec3(1.0, 0.34, 0.12) * sun * 0.8;

                float horizon = 0.43;
                float cell = floor(uv.x * 30.0);
                float localX = fract(uv.x * 30.0);
                float randomHeight = 0.10 + hash(cell + 4.0) * 0.31;
                float buildingTop = horizon + randomHeight;
                float building = step(horizon, uv.y) * step(uv.y, buildingTop);
                float windowX = step(0.18, localX) * (1.0 - step(0.82, localX));
                float windowY = step(0.12, fract((uv.y - horizon) * 34.0));
                float lit = step(0.48, hash(cell * 7.0 + floor((uv.y - horizon) * 34.0)));
                vec3 city = mix(vec3(0.025, 0.035, 0.065), vec3(0.95, 0.43, 0.18),
                    windowX * windowY * lit * 0.8);
                sky = mix(sky, city, building);

                float roadHalf = 0.035 + max(0.0, horizon - uv.y) * 1.34;
                float road = step(abs(uv.x - 0.5), roadHalf) * step(uv.y, horizon);
                float depth = max(0.0, horizon - uv.y);
                float roadGlow = 0.5 + 0.5 * sin(depth * 95.0 + time * 2.2);
                vec3 asphalt = vec3(0.025, 0.035, 0.052) + roadGlow * 0.012;
                float laneX = abs(uv.x - 0.5);
                float lane = 1.0 - smoothstep(0.008, 0.018,
                    abs(laneX - roadHalf * 0.34));
                float dash = step(0.76, fract(depth * 18.0 + time * 1.8));
                float laneMark = lane * dash * step(0.0, depth);
                float edge = 1.0 - smoothstep(0.006, 0.016, abs(laneX - roadHalf * 0.91));
                asphalt += vec3(0.08, 0.42, 0.72) * edge * 0.8;
                asphalt += vec3(0.72, 0.82, 0.95) * laneMark * 0.9;
                sky = mix(sky, asphalt, road);

                float scan = 0.985 + 0.015 * sin(uv.y * 720.0);
                vec3 color = sky * scan;
                color += vec3(0.02, 0.12, 0.22) *
                    (1.0 - smoothstep(0.0, 0.55, abs(uv.x - 0.5))) *
                    (1.0 - smoothstep(0.0, 0.18, abs(uv.y - 0.42)));
                return clamp(color, 0.0, 1.0);
            }

            void main() {
                if (uDemo > 0.5) {
                    vec3 demo = demoScene(vUv, uTime);
                    gl_FragColor = vec4(demo, 1.0);
                } else {
                    vec4 center = texture2D(uTexture, vTexCoord);
                    vec3 around = texture2D(uTexture, vTexCoord + vec2(uTexel.x, 0.0)).rgb
                        + texture2D(uTexture, vTexCoord - vec2(uTexel.x, 0.0)).rgb
                        + texture2D(uTexture, vTexCoord + vec2(0.0, uTexel.y)).rgb
                        + texture2D(uTexture, vTexCoord - vec2(0.0, uTexel.y)).rgb;
                    vec3 sharpened = center.rgb * (1.0 + 4.0 * uSharpen) - around * uSharpen;
                    gl_FragColor = vec4(clamp(sharpened, 0.0, 1.0), center.a);
                }
            }
        """
    }
}
