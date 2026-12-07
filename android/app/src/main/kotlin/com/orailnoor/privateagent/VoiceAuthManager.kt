package com.orailnoor.privateagent

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import androidx.core.content.ContextCompat
import kotlin.math.*

class VoiceAuthManager(private val context: Context) {
    private val prefs = context.getSharedPreferences("aira_voice_auth", Context.MODE_PRIVATE)
    private val sampleRate = 16000
    private val numBands = 14

    fun isVoiceLockEnabled(): Boolean = prefs.getBoolean("voice_lock_enabled", false)

    fun setVoiceLockEnabled(enabled: Boolean) {
        prefs.edit().putBoolean("voice_lock_enabled", enabled).apply()
    }

    fun hasEnrolledVoice(): Boolean = !prefs.getString("owner_voiceprint", null).isNullOrEmpty()

    fun getThreshold(): Double = prefs.getFloat("voice_threshold", 0.78f).toDouble()

    fun setThreshold(threshold: Double) {
        prefs.edit().putFloat("voice_threshold", threshold.toFloat().coerceIn(0.5f, 0.95f)).apply()
    }

    fun clearVoiceProfile() {
        prefs.edit()
            .remove("owner_voiceprint")
            .remove("owner_pitch")
            .remove("enroll_count")
            .putBoolean("voice_lock_enabled", false)
            .apply()
    }

    fun enrollOwnerVoice(durationMs: Int = 3500): Map<String, Any> {
        val samples = recordAudio(durationMs, stopOnSilence = false)
            ?: return mapOf("success" to false, "message" to "Microphone permission missing or mic busy.")

        val voiced = extractVoicedFrames(samples)
        if (voiced.size < sampleRate / 3) {
            return mapOf("success" to false, "message" to "Awaaz bahut kam thi, thoda zor se boliye.")
        }

        val features = computeVoiceprint(voiced)
        val pitch = estimatePitch(voiced)

        val existingStr = prefs.getString("owner_voiceprint", null)
        val existingCount = prefs.getInt("enroll_count", 0)
        val existingPitch = prefs.getFloat("owner_pitch", 0f).toDouble()

        val mergedFeatures: DoubleArray
        val mergedPitch: Double
        val newCount: Int

        if (!existingStr.isNullOrEmpty() && existingCount > 0) {
            val oldVec = existingStr.split(",").mapNotNull { it.toDoubleOrNull() }.toDoubleArray()
            if (oldVec.size == features.size) {
                mergedFeatures = DoubleArray(features.size) { i ->
                    (oldVec[i] * existingCount + features[i]) / (existingCount + 1)
                }
                mergedPitch = if (existingPitch > 0 && pitch > 0) {
                    (existingPitch * existingCount + pitch) / (existingCount + 1)
                } else {
                    max(existingPitch, pitch)
                }
                newCount = existingCount + 1
            } else {
                mergedFeatures = features
                mergedPitch = pitch
                newCount = 1
            }
        } else {
            mergedFeatures = features
            mergedPitch = pitch
            newCount = 1
        }

        normalizeInPlace(mergedFeatures)

        prefs.edit()
            .putString("owner_voiceprint", mergedFeatures.joinToString(","))
            .putFloat("owner_pitch", mergedPitch.toFloat())
            .putInt("enroll_count", newCount)
            .putBoolean("voice_lock_enabled", true)
            .apply()

        return mapOf(
            "success" to true,
            "samplesCount" to newCount,
            "pitchHz" to mergedPitch.roundToInt(),
            "message" to "Owner voice enrolled ($newCount sample(s))."
        )
    }

    fun verifySpeaker(durationMs: Int = 2200): Map<String, Any> {
        if (!isVoiceLockEnabled() || !hasEnrolledVoice()) {
            return mapOf("matched" to true, "similarity" to 1.0, "reason" to "Voice lock disabled")
        }

        val storedStr = prefs.getString("owner_voiceprint", null) ?: ""
        val ownerVec = storedStr.split(",").mapNotNull { it.toDoubleOrNull() }.toDoubleArray()
        if (ownerVec.isEmpty()) {
            return mapOf("matched" to true, "similarity" to 1.0, "reason" to "No profile")
        }

        val samples = recordAudio(durationMs, stopOnSilence = true)
            ?: return mapOf("matched" to false, "similarity" to 0.0, "reason" to "Mic unavailable")

        val voiced = extractVoicedFrames(samples)
        if (voiced.size < sampleRate / 5) {
            return mapOf("matched" to false, "similarity" to 0.0, "reason" to "No speech detected")
        }

        val currentVec = computeVoiceprint(voiced)
        val sim = cosineSimilarity(ownerVec, currentVec)

        val ownerPitch = prefs.getFloat("owner_pitch", 0f).toDouble()
        val currentPitch = estimatePitch(voiced)
        var pitchScore = 1.0
        if (ownerPitch > 60 && currentPitch > 60) {
            val ratio = min(ownerPitch, currentPitch) / max(ownerPitch, currentPitch)
            pitchScore = ratio
        }

        val combinedScore = sim * 0.78 + pitchScore * 0.22
        val threshold = getThreshold()
        val matched = combinedScore >= threshold

        return mapOf(
            "matched" to matched,
            "similarity" to (combinedScore * 100).roundToInt() / 100.0,
            "threshold" to threshold,
            "reason" to if (matched) "Owner voice verified" else "Voice does not match owner"
        )
    }

    private fun recordAudio(maxDurationMs: Int, stopOnSilence: Boolean): ShortArray? {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return null
        }

        val minBuf = AudioRecord.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuf <= 0) return null

        val recorder = try {
            AudioRecord(
                MediaRecorder.AudioSource.MIC,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                max(minBuf * 2, sampleRate)
            )
        } catch (_: Exception) {
            return null
        }

        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            return null
        }

        val totalSamples = (sampleRate * maxDurationMs) / 1000
        val out = ShortArray(totalSamples)
        val chunk = ShortArray(1024)
        var offset = 0
        var heardSpeech = false
        var silentChunksAfterSpeech = 0

        try {
            recorder.startRecording()
            while (offset < totalSamples) {
                val read = recorder.read(chunk, 0, min(chunk.size, totalSamples - offset))
                if (read <= 0) break
                System.arraycopy(chunk, 0, out, offset, read)
                offset += read

                if (stopOnSilence) {
                    var sumSq = 0.0
                    for (i in 0 until read) {
                        val v = chunk[i].toDouble()
                        sumSq += v * v
                    }
                    val rms = sqrt(sumSq / read)
                    if (rms > 450.0) {
                        heardSpeech = true
                        silentChunksAfterSpeech = 0
                    } else if (heardSpeech) {
                        silentChunksAfterSpeech++
                        // ~600ms of silence after speech -> stop early
                        if (silentChunksAfterSpeech >= 9 && offset > sampleRate / 2) {
                            break
                        }
                    }
                }
            }
        } catch (_: Exception) {
            return null
        } finally {
            try {
                recorder.stop()
            } catch (_: Exception) {
            }
            recorder.release()
        }

        return out.copyOf(offset)
    }

    private fun extractVoicedFrames(samples: ShortArray): DoubleArray {
        val frameSize = 512
        val kept = ArrayList<Double>()
        var i = 0
        while (i + frameSize <= samples.size) {
            var sumSq = 0.0
            for (j in 0 until frameSize) {
                val v = samples[i + j] / 32768.0
                sumSq += v * v
            }
            val rms = sqrt(sumSq / frameSize)
            if (rms > 0.015) {
                for (j in 0 until frameSize) {
                    kept.add(samples[i + j] / 32768.0)
                }
            }
            i += frameSize
        }
        return kept.toDoubleArray()
    }

    private fun computeVoiceprint(samples: DoubleArray): DoubleArray {
        val frameSize = 512
        val hop = 256
        val bands = DoubleArray(numBands)
        var zcrSum = 0.0
        var centroidSum = 0.0
        var frames = 0

        val minFreq = 80.0
        val maxFreq = 4000.0
        val bandFreqs = DoubleArray(numBands) { idx ->
            minFreq * (maxFreq / minFreq).pow(idx.toDouble() / (numBands - 1))
        }

        var pos = 0
        while (pos + frameSize <= samples.size && frames < 60) {
            var zcr = 0
            for (j in 1 until frameSize) {
                if ((samples[pos + j] >= 0) != (samples[pos + j - 1] >= 0)) zcr++
            }
            zcrSum += zcr.toDouble() / frameSize

            var weightedFreq = 0.0
            var totalMag = 1e-9

            for (b in 0 until numBands) {
                val targetFreq = bandFreqs[b]
                val k = (targetFreq * frameSize / sampleRate)
                val omega = 2.0 * PI * k / frameSize
                val coeff = 2.0 * cos(omega)
                var s0 = 0.0
                var s1 = 0.0
                var s2 = 0.0
                for (n in 0 until frameSize) {
                    val win = 0.54 - 0.46 * cos(2.0 * PI * n / (frameSize - 1))
                    s0 = samples[pos + n] * win + coeff * s1 - s2
                    s2 = s1
                    s1 = s0
                }
                val power = max(1e-9, s1 * s1 + s2 * s2 - coeff * s1 * s2)
                val logPower = ln(1.0 + power)
                bands[b] += logPower
                weightedFreq += targetFreq * power
                totalMag += power
            }

            centroidSum += (weightedFreq / totalMag) / maxFreq
            frames++
            pos += hop
        }

        val vec = DoubleArray(numBands + 2)
        if (frames > 0) {
            for (b in 0 until numBands) vec[b] = bands[b] / frames
            vec[numBands] = zcrSum / frames
            vec[numBands + 1] = centroidSum / frames
        }
        normalizeInPlace(vec)
        return vec
    }

    private fun estimatePitch(samples: DoubleArray): Double {
        val frameSize = min(2048, samples.size)
        if (frameSize < 512) return 0.0
        val minLag = sampleRate / 350 // 350 Hz
        val maxLag = sampleRate / 75  // 75 Hz
        var bestLag = 0
        var bestCorr = 0.0

        val start = max(0, samples.size / 2 - frameSize / 2)
        for (lag in minLag..min(maxLag, frameSize / 2)) {
            var corr = 0.0
            var norm1 = 0.0
            var norm2 = 0.0
            for (i in 0 until frameSize - lag) {
                val a = samples[start + i]
                val b = samples[start + i + lag]
                corr += a * b
                norm1 += a * a
                norm2 += b * b
            }
            val denom = sqrt(norm1 * norm2)
            val normCorr = if (denom > 1e-9) corr / denom else 0.0
            if (normCorr > bestCorr) {
                bestCorr = normCorr
                bestLag = lag
            }
        }
        return if (bestCorr > 0.35 && bestLag > 0) sampleRate.toDouble() / bestLag else 0.0
    }

    private fun normalizeInPlace(vec: DoubleArray) {
        var norm = 0.0
        for (v in vec) norm += v * v
        norm = sqrt(norm)
        if (norm > 1e-9) {
            for (i in vec.indices) vec[i] /= norm
        }
    }

    private fun cosineSimilarity(a: DoubleArray, b: DoubleArray): Double {
        if (a.size != b.size) return 0.0
        var dot = 0.0
        var na = 0.0
        var nb = 0.0
        for (i in a.indices) {
            dot += a[i] * b[i]
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        val denom = sqrt(na) * sqrt(nb)
        return if (denom > 1e-9) (dot / denom).coerceIn(0.0, 1.0) else 0.0
    }
}
