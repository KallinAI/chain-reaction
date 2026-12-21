# Chemicality Web export template

The project ships a single-threaded Godot 4.7.2 release template so a normal
Web export does not need a compiler. The game shell loads its WebAssembly and
JavaScript together. Keep the editor, template, and shell adapter in sync.

Godot's [GLES3 initialization](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shader_gles3.cpp#L703-L719)
builds default programs for every variant of each material. The patch keeps
each variant's cache and lets the normal bind path compile a program when a
draw requests it. This applies only to Web 3D scene shaders. Canvas, sky,
other passes and native builds retain the engine defaults. The game still draws
the field and combat samples before enabling Set Out.

## Rebuilding

Run the following from this directory with Bash, Python 3, Git, curl and patch.
The checked-in archive was built on macOS arm64 with Python 3.13.5. Keep the
published archive and this patch together when updating Godot. Review binding
and compilation again before porting the patch to another engine revision.

```bash
set -e
template="$PWD"
work="$(mktemp -d)"
cd "$work"
python3 -m venv .build
source .build/bin/activate
python3 -m pip install scons==4.9.1
git clone https://github.com/emscripten-core/emsdk.git
git -C emsdk checkout 5ae2b4675db7bf3f066f9b2c74f6e45837e2c0dd
./emsdk/emsdk install 4.0.11
./emsdk/emsdk activate 4.0.11
source emsdk/emsdk_env.sh
rev=ed1daf0bf001b61586d9930840f2f1394092c079
curl -fsSL "https://codeload.github.com/godotengine/godot/tar.gz/$rev" -o godot.tar.gz
echo 'e607e9985e1c201bc9cdc1aec8a120f0c3f53b9603f1f828e2b748534a2471ef  godot.tar.gz' | shasum -a 256 -c -
tar -xzf godot.tar.gz
cd "godot-$rev"
patch -p1 < "$template/scene-variants.patch"
scons -j12 platform=web target=template_release arch=wasm32 threads=no optimize=size lto=thin use_closure_compiler=no
cp bin/godot.web.template_release.wasm32.nothreads.zip "$template/godot-4.7.2-web.zip"
```

SHA-256 of the supplied archive is
`9bec29d352bfc15e44218bf70cae25eb4b2848a3e115443627df5609dae693aa`.
Build paths and archive timestamps may differ across machines. See
[Godot's license](LICENSE.txt) and [third-party notices](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/COPYRIGHT.txt).
The ZIP stays outside the game pack. Run the [Web checks](../../../docs/WEB_DEPLOYMENT.md)
and exercise a fresh Scavenge visit in a browser after a rebuild.
