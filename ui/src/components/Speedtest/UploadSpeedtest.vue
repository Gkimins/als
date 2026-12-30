<script setup>
import axios from 'axios'
import { onUnmounted, ref } from 'vue'
import { useAppStore } from '@/stores/app'
const appStore = useAppStore()

const UPLOAD_SIZE = '100MB'
const UPLOAD_BYTES = 100 * 1024 * 1024
const CHUNK_BYTES = 1024 * 1024

const uploading = ref(false)
const progress = ref(0)
const liveSpeed = ref('')
const result = ref('')
const errorText = ref('')
let controller = null

const formatMbps = (bytes, ms) => {
  if (ms <= 0) return '...'
  return ((bytes * 8) / (ms * 1000)).toFixed(2) + ' Mbps'
}

const buildPayload = () => {
  // crypto.getRandomValues is limited to 65536 bytes per call
  const chunk = new Uint8Array(CHUNK_BYTES)
  for (let offset = 0; offset < CHUNK_BYTES; offset += 65536) {
    crypto.getRandomValues(chunk.subarray(offset, offset + 65536))
  }
  return new Blob(new Array(UPLOAD_BYTES / CHUNK_BYTES).fill(chunk), {
    type: 'application/octet-stream'
  })
}

const startUpload = async () => {
  uploading.value = true
  progress.value = 0
  liveSpeed.value = ''
  result.value = ''
  errorText.value = ''
  controller = new AbortController()

  const startedAt = performance.now()
  try {
    const response = await axios.post(
      './session/' + appStore.sessionId + '/speedtest/upload/' + UPLOAD_SIZE,
      buildPayload(),
      {
        timeout: 0,
        signal: controller.signal,
        headers: { 'Content-Type': 'application/octet-stream' },
        onUploadProgress: (e) => {
          progress.value = Math.floor((e.loaded / UPLOAD_BYTES) * 100)
          liveSpeed.value = formatMbps(e.loaded, performance.now() - startedAt)
        }
      }
    )
    const data = response.data
    if (!data.success) throw new Error(data.error)
    progress.value = 100
    result.value = formatMbps(data.bytes, data.duration_ms)
  } catch (err) {
    if (!axios.isCancel(err)) {
      errorText.value = err.response?.data?.error || err.message
    }
  } finally {
    uploading.value = false
    controller = null
  }
}

const cancelUpload = () => {
  if (controller) controller.abort()
}

onUnmounted(cancelUpload)
</script>

<template>
  <n-space vertical align="center">
    <h3>{{ $t('upload_speedtest') }}</h3>
    <n-space align="center">
      <n-button
        strong
        secondary
        size="small"
        type="info"
        :loading="uploading"
        :disabled="uploading"
        @click="startUpload"
        >{{ UPLOAD_SIZE }}</n-button
      >
      <n-button v-if="uploading" size="small" type="warning" @click="cancelUpload">{{
        $t('upload_speedtest_cancel')
      }}</n-button>
    </n-space>
    <div v-if="uploading" style="width: 300px; text-align: center">
      <n-progress type="line" :percentage="progress" :indicator-placement="'inside'" />
      <div>{{ $t('upload_speedtest_uploading') }} {{ liveSpeed }}</div>
    </div>
    <div v-if="result">{{ $t('upload_speedtest_result') }}: {{ result }}</div>
    <n-text v-if="errorText" type="error"
      >{{ $t('upload_speedtest_failed') }}: {{ errorText }}</n-text
    >
  </n-space>
</template>
