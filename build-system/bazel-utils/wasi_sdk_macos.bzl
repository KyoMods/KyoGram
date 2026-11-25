"""Fetch the pinned WASI SDK for the Mac executing the Bazel build."""

_SDK_NAMES_AND_HASHES = {
    "aarch64": ("arm64", "85c997a2665ead91673b5bb88b7d0df3fc8900df3bfa244f720d478187bbdc78"),
    "x86_64": ("x86_64", "18f3f201ba9734e6a4455b0b6410690395a55e9ffa9f6f5066f66083a94b93b3"),
}

def _wasi_sdk_macos_impl(ctx):
    arch = {"arm64": "aarch64", "amd64": "x86_64"}.get(ctx.os.arch, ctx.os.arch)
    if arch not in _SDK_NAMES_AND_HASHES:
        fail("Unsupported WASI SDK host architecture: " + arch)
    sdk_arch, sha256 = _SDK_NAMES_AND_HASHES[arch]
    archive = "wasi-sdk-33.0-{}-macos".format(sdk_arch)
    ctx.download_and_extract(
        url = "https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-33/{}.tar.gz".format(archive),
        sha256 = sha256,
        stripPrefix = archive,
    )
    ctx.file("BUILD.bazel", ctx.attr.build_file_content)

wasi_sdk_macos = repository_rule(
    implementation = _wasi_sdk_macos_impl,
    attrs = {"build_file_content": attr.string(mandatory = True)},
)
