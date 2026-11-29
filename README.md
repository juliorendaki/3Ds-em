# Proto3DS - protótipo educacional de emulador 3DS para Android (arm64-v8a)

NÃO é um emulador funcional. É um esqueleto modular: core C++20 puro + renderer GLES 3.0 + UI Kotlin.
Tudo marcado "simplificação didática" / "a verificar" no código deve ser conferido na 3dbrew (https://www.3dbrew.org).

## Estrutura
app/src/main/java/com/example/proto3ds/  MainActivity (SAF + SurfaceView), ControlsView (D-Pad/A/B), NativeBridge (JNI)
app/src/main/cpp/jni/                    jni_bridge.cpp  - só converte tipos e delega
app/src/main/cpp/renderer/               EGL + GLES 3.0 em thread própria, desenha as 2 telas (aspecto preservado)
app/src/main/cpp/core/                   C++ puro (sem JNIEnv/Context)
    common/ loader/ memory/ cpu/arm11/ system/hle/ gpu/pica200/ emulator.{h,cpp}
app/src/main/cpp/tests/test_arm11.cpp    testes de host

## Build
Android Studio (Hedgehog+), SDK 34, NDK + CMake 3.22.1 (SDK Manager). Abra a pasta raiz e rode no aparelho arm64.
Ao abrir, o app já roda um programa ARM embutido: quadrado central VERDE = CPU+flags+SVC ok;
cantos branco/vermelho/verde/azul = orientação correta; barra preta andando = loop vivo;
tocar nos botões acende os quadrados amarelos na tela inferior.

## Testes de host (sem Android)
cd app/src/main/cpp && g++ -std=c++20 -Wall -Wextra -I. -o /tmp/t tests/test_arm11.cpp core/emulator.cpp \
  core/loader/loader_3dsx.cpp core/memory/memory.cpp core/cpu/arm11/arm11.cpp core/system/hle/svc.cpp \
  core/gpu/pica200/pica200.cpp -pthread && /tmp/t
(ou: cmake -S app/src/main/cpp -B build && cmake --build build && ./build/test_arm11)

## Depuração no Android
- Logs do emulador:   adb logcat -s Emu3DS:V
- Tracing de CPU/memória: em app/build.gradle.kts descomente  arguments += listOf("-DEMU_TRACE_CPU=ON","-DEMU_TRACE_MEM=ON")
  (cada instrução loga PC/opcode/regs; cada acesso loga endereço/valor). Opcode não implementado SEMPRE loga pc, opcode, r0-r15 e CPSR.
- Quadrado de status: cinza=sem programa, azul=rodando, verde=ExitProcess, VERMELHO=erro (veja o logcat).
- Travamento/ANR: ANR = UI thread bloqueada. Aqui a CPU e o GL rodam em threads próprias; a leitura da ROM roda em Thread. Se houver ANR:
  adb pull /data/anr  (ou  adb bugreport) e procure pela stack da thread "main". Dica: StrictMode.enableDefaults() em debug.
  Emulador "travado" mas UI viva = CPU parada em loop: ligue EMU_TRACE_CPU e veja o PC repetindo.
- OpenGL ES: glGetError já é checado (CheckGl) e vai para o logcat. Para validar de verdade use RenderDoc / Android GPU Inspector.
  (Se migrar para Vulkan: habilite as Validation Layers - VK_LAYER_KHRONOS_validation - no APK de debug.)
- Perda de superfície (minimizar/rotacionar): surfaceDestroyed -> renderer.reset() faz join da thread GL e solta a ANativeWindow;
  surfaceCreated recria EGL, shaders e texturas do zero. O core (CPU/memória) NÃO é afetado. onPause/onResume pausam a thread de emulação.

## Plano incremental (6 etapas)
1. Testes unitários do ARM11 no host: LDM/STM, MUL, LDRH/STRH, offsets em registrador, shifts por registrador, MRS/MSR; comparar com
   um simulador de referência / suíte de testes ARM; só então modos privilegiados e exceções.
2. Loader 3DSX completo: aplicar relocações (absolutas/relativas), alinhamentos reais, SMDH/RomFS; depois ler o cabeçalho .3ds/.cci (NCSD).
3. SVC/HID/serviços HLE: tabela de serviços (srv:, hid:USER, apt:U, fs:USER, gsp::Gpu), IPC via TLS, handles, threads+escalonador;
   alimentar o estado HID com SetButtonState (já chega ao core).
4. Saída real no framebuffer: o programa guest escreve no framebuffer (formato/rotação reais) e o frontend o apresenta no lugar do padrão de teste.
5. Fila de comandos da PICA200: registradores GPU, listas de comandos via GSP, rasterizador em software primeiro, depois shaders/tradução para GL/Vulkan.
6. Desempenho e portabilidade: perfilar, timing por ciclos, cache de blocos; JIT ARM->ARM64 (W^X, cache flush) e backend Vulkan.

---
# Versão Windows (desktop, SDL2)
Pasta `desktop/`: mesmo core C++ do Android + frontend SDL2 (`desktop/frontend/main.cpp`).

## Compilar no Windows (Visual Studio 2022 + vcpkg)
1. Instale Visual Studio 2022 (carga "Desenvolvimento para desktop com C++"), CMake e vcpkg (`git clone https://github.com/microsoft/vcpkg && vcpkg\bootstrap-vcpkg.bat`).
2. No "Developer PowerShell":
   cmake -S desktop -B build -DCMAKE_TOOLCHAIN_FILE=C:/caminho/vcpkg/scripts/buildsystems/vcpkg.cmake
   cmake --build build --config Release
   ctest --test-dir build -C Release        (roda os testes do core)
3. Executar:  build\Release\proto3ds.exe  [caminho\jogo.3dsx]     (ou arraste o .3dsx para a janela)
   (vcpkg copia SDL2.dll para a pasta do .exe automaticamente.)
MinGW/MSYS2 também serve: pacman -S mingw-w64-x86_64-SDL2 mingw-w64-x86_64-cmake  e  cmake -S desktop -B build -G Ninja.

## Controles
Setas = D-Pad | Z = A | X = B | P = pausa | Esc = sair. Título da janela mostra FPS.
Sem ROM, roda o programa ARM de teste: quadrado central verde = CPU ok; botões acendem na tela inferior.

## Diferenças em relação ao Android
- Loader: `Load3dsxFromPath` (std::ifstream, portátil). O `Load3dsxFromFd` (POSIX) fica fora do build no Windows.
- Apresentação: SDL_Renderer (ABGR8888) em vez de EGL/GLES; entrada por teclado em vez de ControlsView.
- Logs: console (stderr). Tracing: -DEMU_TRACE_CPU=ON / -DEMU_TRACE_MEM=ON no cmake.

## Gerar o .exe
- Mais fácil: `build_windows.bat` (Developer Command Prompt do VS 2022, com VCPKG_ROOT definido) -> gera `proto3ds.exe` estático.
- Sem instalar nada: suba o projeto no GitHub e rode o workflow `.github/workflows/build-windows.yml` (aba Actions); baixe o artefato `proto3ds-windows-x64`.
