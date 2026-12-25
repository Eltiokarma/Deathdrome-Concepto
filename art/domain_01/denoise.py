"""Quita el ruido del horneado con el Open Image Denoise que ya trae Blender (sin GPU)."""
import ctypes
from pathlib import Path

import bpy
import numpy as np

CPU, FLOAT3 = 1, 3


def _library():
    lib = ctypes.CDLL(str(Path(bpy.__file__).parents[4] / "lib/libOpenImageDenoise.so.2"))
    pointer, text, size = ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t
    lib.oidnNewDevice.restype = lib.oidnNewFilter.restype = lib.oidnNewBuffer.restype = pointer
    lib.oidnGetBufferData.restype = pointer
    lib.oidnNewDevice.argtypes = [ctypes.c_int]
    lib.oidnCommitDevice.argtypes = [pointer]
    lib.oidnNewFilter.argtypes = [pointer, text]
    lib.oidnNewBuffer.argtypes = [pointer, size]
    lib.oidnGetBufferData.argtypes = [pointer]
    lib.oidnSetFilterImage.argtypes = [pointer, text, pointer, ctypes.c_int] + [size] * 5
    lib.oidnSetFilterBool.argtypes = [pointer, text, ctypes.c_bool]
    for name in ("oidnCommitFilter", "oidnExecuteFilter", "oidnReleaseFilter",
                 "oidnReleaseBuffer", "oidnReleaseDevice"):
        getattr(lib, name).argtypes = [pointer]
    lib.oidnGetDeviceError.argtypes = [pointer, ctypes.POINTER(text)]
    return lib


def clean(image, albedo, normal):
    """`albedo` y `normal` son guías sin ruido, del mismo tamaño: con un color distinto por cara,
    el filtro no mezcla caras que solo son vecinas en el mapa."""
    lib = _library()
    images = [np.ascontiguousarray(item, np.float32) for item in (image, albedo, normal)]
    height, width, _channels = images[0].shape
    device = lib.oidnNewDevice(CPU)
    lib.oidnCommitDevice(device)
    work = lib.oidnNewFilter(device, b"RT")
    buffers = []
    for name, item in zip((b"color", b"albedo", b"normal"), images):
        buffer = lib.oidnNewBuffer(device, item.nbytes)
        ctypes.memmove(lib.oidnGetBufferData(buffer), item.ctypes.data, item.nbytes)
        lib.oidnSetFilterImage(work, name, buffer, FLOAT3, width, height, 0, 0, 0)
        buffers.append(buffer)
    output = lib.oidnNewBuffer(device, images[0].nbytes)
    buffers.append(output)
    lib.oidnSetFilterImage(work, b"output", output, FLOAT3, width, height, 0, 0, 0)
    lib.oidnSetFilterBool(work, b"hdr", True)
    lib.oidnSetFilterBool(work, b"cleanAux", True)
    lib.oidnCommitFilter(work)
    lib.oidnExecuteFilter(work)
    message = ctypes.c_char_p()
    if lib.oidnGetDeviceError(device, ctypes.byref(message)):
        raise RuntimeError(message.value.decode())
    result = np.empty_like(images[0])
    ctypes.memmove(result.ctypes.data, lib.oidnGetBufferData(output), result.nbytes)
    lib.oidnReleaseFilter(work)
    for buffer in buffers:
        lib.oidnReleaseBuffer(buffer)
    lib.oidnReleaseDevice(device)
    return result
