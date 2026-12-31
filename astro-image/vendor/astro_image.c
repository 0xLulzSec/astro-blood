/* astro_image shim over stb single-header libraries (public domain).
   One transform entry point keeps the Blood FFI surface tiny.

   Hardening (C4/H8-img): every size that crosses this boundary is
   bounded before it is used. Input bytes, decoded dimensions and
   pixel count are validated from the header (stbi_info) BEFORE any
   decode allocation, the output geometry is validated in 64-bit
   before truncation to int, and the encode sink uses size_t with
   explicit overflow checks plus an error flag that propagates to a
   NULL return — a failed realloc or an over-cap encode can never
   surface as a silently truncated "successful" image. */
#include <stdlib.h>
/* stb_image_write's stretchy buffer only asserts on realloc
   failure; in an NDEBUG build that assert vanishes and the next
   push writes past the old capacity. Force a controlled abort on
   any stb assertion (genuine OOM under the caps below) instead of
   heap corruption. */
#define ASTRO_IMG_ASSERT(x) do { if (!(x)) abort(); } while (0)
#define STBI_ASSERT(x) ASTRO_IMG_ASSERT(x)
#define STBIW_ASSERT(x) ASTRO_IMG_ASSERT(x)
#define STBIR_ASSERT(x) ASTRO_IMG_ASSERT(x)
#define STB_IMAGE_IMPLEMENTATION
#define STBI_NO_STDIO
/* Reject any single dimension above the output cap inside stb too,
   so even a header whose info/decode dimensions disagree cannot
   make the decoder allocate beyond 16384 x 16384. */
#define STBI_MAX_DIMENSIONS 16384
#include "stb_image.h"
#define STB_IMAGE_WRITE_IMPLEMENTATION
#define STBI_WRITE_NO_STDIO
#include "stb_image_write.h"
#define STB_IMAGE_RESIZE_IMPLEMENTATION
#include "stb_image_resize.h"
#include <limits.h>
#include <stdint.h>
#include <string.h>

/* Caps mirrored in astro-image/lib.blood (pre-FFI validation). */
#define ASTRO_IMG_MAX_INPUT_BYTES ((size_t)64 * 1024 * 1024)
#define ASTRO_IMG_MAX_DIM 16384
#define ASTRO_IMG_MAX_PIXELS ((int64_t)64 * 1024 * 1024)
#define ASTRO_IMG_MAX_OUTPUT_BYTES ((size_t)128 * 1024 * 1024)

static int dims_ok(int w, int h, int comp) {
    if (w < 1 || h < 1 || w > ASTRO_IMG_MAX_DIM || h > ASTRO_IMG_MAX_DIM)
        return 0;
    if (comp < 1 || comp > 4) return 0;
    return (int64_t)w * (int64_t)h <= ASTRO_IMG_MAX_PIXELS;
}

int astro_img_info(const unsigned char *data, int len, int *w, int *h, int *comp) {
    if (w) *w = 0;
    if (h) *h = 0;
    if (comp) *comp = 0;
    if (!data || !w || !h || !comp) return 0;
    if (len < 1 || (size_t)len > ASTRO_IMG_MAX_INPUT_BYTES) return 0;
    int iw = 0, ih = 0, icomp = 0;
    if (!stbi_info_from_memory(data, len, &iw, &ih, &icomp)) return 0;
    if (!dims_ok(iw, ih, icomp)) return 0;
    *w = iw; *h = ih; *comp = icomp;
    return 1;
}

struct out_buf {
    unsigned char *buf;
    size_t len;
    size_t cap;
    int err;
};

/* stb write callback. Any failure (bad size, overflow, over the
   output cap, realloc failure) sets err and drops the chunk; the
   caller checks err and fails the whole transform. */
static void grow(void *ctx, void *data, int size) {
    struct out_buf *out = (struct out_buf *)ctx;
    if (out->err) return;
    if (size < 0 || (size > 0 && !data)) { out->err = 1; return; }
    if (size == 0) return;
    size_t chunk = (size_t)size;
    if (chunk > ASTRO_IMG_MAX_OUTPUT_BYTES ||
        out->len > ASTRO_IMG_MAX_OUTPUT_BYTES - chunk) {
        out->err = 1;
        return;
    }
    size_t need = out->len + chunk; /* <= cap, cannot overflow */
    if (need > out->cap) {
        size_t ncap = out->cap ? out->cap : (size_t)65536;
        while (ncap < need) {
            if (ncap > ASTRO_IMG_MAX_OUTPUT_BYTES / 2) {
                ncap = ASTRO_IMG_MAX_OUTPUT_BYTES;
                break;
            }
            ncap *= 2;
        }
        unsigned char *nb = (unsigned char *)realloc(out->buf, ncap);
        if (!nb) { out->err = 1; return; } /* old buf kept for free */
        out->buf = nb;
        out->cap = ncap;
    }
    memcpy(out->buf + out->len, data, chunk);
    out->len = need;
}

/* mode: 0 resize exact w x h, 1 fit width w (keep aspect), 2 thumbnail
   crop-fill w x h, 3 convert only. format: 0 png, 1 jpeg, 2 bmp.
   Returns malloc'd encoded bytes or NULL; *out_len set on success,
   zeroed on entry so a failure never leaves a stale length. */
unsigned char *astro_img_transform(const unsigned char *data, int len, int mode,
                                  int tw, int th, int quality, int format,
                                  int *out_len) {
    if (!out_len) return NULL;
    *out_len = 0;
    if (!data || len < 1 || (size_t)len > ASTRO_IMG_MAX_INPUT_BYTES)
        return NULL;
    if (mode < 0 || mode > 3 || format < 0 || format > 2) return NULL;
    if ((mode == 0 || mode == 2) &&
        (tw < 1 || th < 1 || tw > ASTRO_IMG_MAX_DIM || th > ASTRO_IMG_MAX_DIM ||
         (int64_t)tw * (int64_t)th > ASTRO_IMG_MAX_PIXELS))
        return NULL;
    if (mode == 1 && (tw < 1 || tw > ASTRO_IMG_MAX_DIM)) return NULL;
    if (quality < 1) quality = 1;
    if (quality > 100) quality = 100;

    /* Validate the source geometry from the header before decoding:
       a decompression bomb is rejected here, not after allocation. */
    int w = 0, h = 0, comp = 0;
    if (!astro_img_info(data, len, &w, &h, &comp)) return NULL;

    /* Output geometry in 64-bit; reject before any int truncation. */
    int64_t ow = w, oh = h;
    if (mode == 0 || mode == 2) { ow = tw; oh = th; }
    else if (mode == 1) {
        ow = tw;
        oh = (int64_t)h * (int64_t)tw / (int64_t)w;
        if (oh < 1) oh = 1;
    }
    if (ow < 1 || oh < 1 || ow > ASTRO_IMG_MAX_DIM || oh > ASTRO_IMG_MAX_DIM ||
        ow * oh > ASTRO_IMG_MAX_PIXELS)
        return NULL;

    int dw = 0, dh = 0, dcomp = 0;
    unsigned char *px = stbi_load_from_memory(data, len, &dw, &dh, &dcomp, 4);
    if (!px) return NULL;
    /* The decoder must agree with the header we validated. */
    if (dw != w || dh != h || !dims_ok(dw, dh, dcomp)) {
        stbi_image_free(px);
        return NULL;
    }

    unsigned char *src = px;
    int sw = w, sh = h;
    unsigned char *cropped = NULL;
    if (mode == 2) { /* center-crop to target aspect first */
        int64_t lhs = (int64_t)w * th, rhs = (int64_t)h * tw;
        int64_t cw = w, ch = h;
        if (lhs > rhs) cw = (int64_t)h * tw / th;
        else ch = (int64_t)w * th / tw;
        if (cw < 1) cw = 1;
        if (ch < 1) ch = 1;
        if (cw > w) cw = w;
        if (ch > h) ch = h;
        int x0 = (w - (int)cw) / 2, y0 = (h - (int)ch) / 2;
        cropped = (unsigned char *)malloc((size_t)cw * (size_t)ch * 4);
        if (!cropped) { stbi_image_free(px); return NULL; }
        for (int64_t y = 0; y < ch; y++)
            memcpy(cropped + (size_t)y * (size_t)cw * 4,
                   px + ((size_t)(y + y0) * (size_t)w + (size_t)x0) * 4,
                   (size_t)cw * 4);
        src = cropped; sw = (int)cw; sh = (int)ch;
    }

    unsigned char *resized = NULL;
    if (ow != sw || oh != sh) {
        resized = (unsigned char *)malloc((size_t)ow * (size_t)oh * 4);
        if (!resized ||
            !stbir_resize_uint8(src, sw, sh, 0, resized, (int)ow, (int)oh, 0, 4)) {
            free(resized); free(cropped); stbi_image_free(px); return NULL;
        }
        src = resized;
    }

    struct out_buf out = { NULL, 0, 0, 0 };
    int ok = 0;
    if (format == 1)
        ok = stbi_write_jpg_to_func(grow, &out, (int)ow, (int)oh, 4, src, quality);
    else if (format == 2)
        ok = stbi_write_bmp_to_func(grow, &out, (int)ow, (int)oh, 4, src);
    else
        ok = stbi_write_png_to_func(grow, &out, (int)ow, (int)oh, 4, src,
                                    (int)ow * 4);
    free(resized); free(cropped); stbi_image_free(px);
    if (!ok || out.err || !out.buf || out.len == 0 ||
        out.len > (size_t)INT_MAX) {
        free(out.buf);
        return NULL;
    }
    *out_len = (int)out.len;
    return out.buf;
}

void astro_img_free(unsigned char *p) { free(p); }
