// Poids GGUF Q8_0 (blocs de 34 octets : une échelle fp16 puis 32 entiers) -> bf16.
#include <stdint.h>
#include <string.h>
#include <immintrin.h>
void q8_bf16(const uint8_t *src, uint16_t *dst, int64_t nb) {
  for (int64_t b = 0; b < nb; b++) {
    const uint8_t *p = src + 34 * b; uint16_t h; memcpy(&h, p, 2);
    __m512 d = _mm512_set1_ps(_cvtsh_ss(h));
    __m256i q = _mm256_loadu_si256((const __m256i *)(p + 2));
    __m512 a = _mm512_mul_ps(_mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm256_castsi256_si128(q))), d);
    __m512 c = _mm512_mul_ps(_mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm256_extracti128_si256(q, 1))), d);
    _mm512_storeu_si512((void *)(dst + 32 * b), (__m512i)_mm512_cvtne2ps_pbh(c, a));
  }
}
