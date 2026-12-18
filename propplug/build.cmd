@echo off
setlocal
cd /d "%~dp0.."
if not exist "propplug\build" mkdir "propplug\build"
cl /nologo /std:c++20 /EHa /O2 /MT /LD /Ithird_party\vise\sdk\include propplug\plugin.cpp /Fopropplug\build\plugin.obj /Fepropplug\build\vi-emotes-prop-anim.asi /link /NOLOGO
