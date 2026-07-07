# msobj140_proxy.dll

Proxy DLL для `msobj140.dll` (x64). Перенаправляет все 32 экспорта (16 C++ декорированных + 16 plain) в оригинальную DLL через механизм forwarder-экспортов Windows.

## Как это работает

Используется механизм **forwarder-экспортов** линкера MSVC. Каждый экспорт вида:

```
msobj140_proxy.Foo = msobj140.Foo
```

Линкер сам генерирует код, который перенаправляет вызов в оригинальную DLL. Это нулевой оверхед.

## Требования

- Visual Studio 2017/2019/2022 с инструментами для C++ (x64)
- CMake 3.10+
- Оригинальная `msobj140.dll` (x64)

## Сборка

### 1. Генерация `.lib` и `.def`

Поместите `msobj140.dll` в корень репозитория и запустите:

```cmd
powershell -ExecutionPolicy Bypass -File scripts\generate_proxy.ps1
copy generated\msobj140.lib src\
copy generated\msobj140_proxy.def src\
```

### 2. Сборка

```cmd
cmake -B build -G "Visual Studio 15 2017" -A x64
cmake --build build --config Release
```

Готовый файл: `build\Release\msobj140_proxy.dll`

### 3. Использование

Поместите `msobj140_proxy.dll` в ту же директорию, где находится оригинальная `msobj140.dll`. Приложение, которое загружает `msobj140_proxy.dll`, будет автоматически перенаправлять вызовы в `msobj140.dll`.

## Экспортируемые функции (32)

| # | Декорированное имя | Plain имя |
|---|-------------------|-----------|
| 1 | `?FCreate2@ObjectCode@objf@@...` | |
| 2 | `?FCreate2W@ObjectCode@objf@@...` | |
| 3 | `?FCreate@Image@objf@@...` (char const*) | |
| 4 | `?FCreate@Image@objf@@...` (uchar*) | |
| 5 | `?FCreate@Library@objf@@...` | |
| 6 | `?FCreate@ObjectCode@objf@@...` | `ObjectCodeGet` |
| 7 | `?FCreateFromBytes@ObjectCode@objf@@...` | |
| 8 | `?FCreateFromBytesW@ObjectCode@objf@@...` | |
| 9 | `?FCreateReader@IDebugSSectionReader@@...` (w/o DSR_EC) | |
| 10 | `?FCreateReader@IDebugSSectionReader@@...` (w/ DSR_EC) | |
| 11 | `?FCreateW@Image@objf@@...` | |
| 12 | `?FCreateW@Library@objf@@...` | |
| 13 | `?FCreateW@ObjectCode@objf@@...` | `ObjectCodeGetW` |
| 14 | `?FCreateWriter@IDebugSSectionWriter@@...` | |
| 15 | `?get@FunctionSymbols@@...` (RefPtr) | |
| 16 | `?get@FunctionSymbols@@...` (char const*) | `FuncSymsGet` |
| 17 | | `ESVGet` |
| 18 | | `ESVNext` |
| 19 | | `ESVRelease` |
| 20 | | `ESVReset` |
| 21 | | `FSGetEnumLocals` |
| 22 | | `FSGetEnumParams` |
| 23 | | `FSGetFrameInfo` |
| 24 | | `FSRelease` |
| 25 | | `FuncSymsGet` |
| 26 | | `OCRelease` |
| 27 | | `ObjectCodeGet` |
| 28 | | `ObjectCodeGetW` |
| 29 | | `SVName` |
| 30 | | `SVOffBP` |
| 31 | | `SVRelease` |
| 32 | | `SVTypeIndex` |

## Структура проекта

```
msobj140-proxy-dll/
├── CMakeLists.txt              # Система сборки
├── src/
│   ├── dllmain.cpp             # Точка входа DLL
│   ├── msobj140_proxy.def      # Forwarder-экспорты (32 имени)
│   └── msobj140.lib            # Import library (генерируется из msobj140.dll)
├── scripts/
│   └── generate_proxy.ps1      # Скрипт генерации .lib и .def
└── README.md
```