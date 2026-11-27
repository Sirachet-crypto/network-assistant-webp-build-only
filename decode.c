#include <stdint.h>
#include <stdlib.h>
#include <webp/decode.h>

int na_webp_validate(const uint8_t *data, size_t len, int width, int height) {
  WebPBitstreamFeatures info;
  if (!data || len < 25 || len > 262144 || width < 1 || height < 1 ||
      width > 1280 || height > 1280) return 0;
  if (WebPGetFeatures(data, len, &info) != VP8_STATUS_OK ||
      info.has_animation || info.width != width || info.height != height) return 0;
  const size_t size = (size_t)width * (size_t)height * 4;
  uint8_t *rgba = malloc(size);
  if (!rgba) return 0;
  const int ok = WebPDecodeRGBAInto(data, len, rgba, size, width * 4) != NULL;
  free(rgba);
  return ok;
}

int na_webp_version(void) { return WebPGetDecoderVersion(); }
