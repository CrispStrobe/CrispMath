# Lector on Linux x86-64

The shipping build stays on 0.17.15. Only a paired experimental desktop build
may offer the six manually selected Lector profiles. Automatic selection and
web OCR stay unchanged. These checks cover one synthetic Latin page. They do
not measure accuracy on historical books or handwritten pages.

## Reproduce the candidate

Use Ubuntu 26.04. The [first test](https://github.com/CrispStrobe/CrispEmbed/actions/runs/51881912289)
found that the library requires glibc 2.43. In an isolated checkout, stage the
[Flutter plugin](https://github.com/CrispStrobe/CrispEmbed/tree/fc3e467152e7d69ac827480e7731e3ecb1aa16dc/flutter/crispembed)
under `.ci/CrispEmbed/flutter/crispembed`. Verify the binding checkout against
`fc3e467152e7d69ac827480e7731e3ecb1aa16dc` before building. Use the
[Linux archive](https://github.com/CrispStrobe/CrispEmbed/actions/runs/51875690554/artifacts/17884049982)
with SHA-256 `5d5dcb46383b947b989d1b952c0820dabc0c70dc0fa7ccb28018a5f3f4da752d`.
Copy its `lib/*.so*` into the plugin's `linux/lib/` directory.
The Actions archive expires. A rebuilt library needs fresh qualification.

Build with `--dart-define=CRISPMATH_LECTOR_BINDING=fc3e467152e7d69ac827480e7731e3ecb1aa16dc`.
The default build omits this define. The app checks library digests in
[lector_runtime.dart](../lib/engine/lector_runtime.dart) and requires
`CRISPEMBED_QWEN35_OCR=1` and `CRISPEMBED_LECTOR_OCR=1`.
Q8_0 and Q4_K additionally require `CRISPEMBED_QWEN35_QUANT=1`.

## Verify each alias

Run [the offline test](../native_test/lector_page_test.dart) with the same
define. Set `CRISPEMBED_OFFLINE=1`, `CRISPMATH_OCR_APP_EXECUTABLE` to the bundled
executable, `CRISPMATH_OCR_LIBRARY_SHA256` to `28cc8fee150fc203a514bb91f265b5047c8094f8c2e5da8a598c0a1aa492e67b`,
`CRISPMATH_LECTOR_PAGE` to the pinned PNG, `CRISPMATH_LECTOR_ALIAS` to the exact
alias and `CRISPMATH_OCR_MODEL` to its downloaded GGUF. Use the
[immutable conversion reports](https://github.com/CrispStrobe/CrispEmbed/tree/fc3e467152e7d69ac827480e7731e3ecb1aa16dc/tests/results/lector)
for sizes and digests. Require both the native stage and provider to return
“In principio erat Verbum.” Recheck all six variants on a new runtime.
