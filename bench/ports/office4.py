#!/usr/bin/env python3
# Pure-RC4 4-byte key search using the local-memory S-box layout from
# duanfeihongo/gpu-rc4-40-office (MIT), stripped of MD5 and Excel verification.
import sys, time, ctypes, json
# Needs a checkout of https://github.com/duanfeihongo/gpu-rc4-40-office (MIT)
# for its excelrc4.opencl launcher; point GPU_RC4_OFFICE_DIR at it.
import os
sys.path.insert(0, os.environ.get("GPU_RC4_OFFICE_DIR", "gpu-rc4-40-office"))
from excelrc4.opencl import KernelRunner, list_devices

STRIDE = 260
KS = 1 << 32

KERNEL = r"""
#define STRIDE %d
__kernel void crack4(__global const uchar *target,
                     const ulong base,
                     const ulong limit,
                     const uint rnglen,
                     __global uint *found,
                     __local uchar *sbuf)
{
  ulong idx = base + (ulong)get_global_id(0);
  if (idx >= limit) return;

  uchar key[4];
  key[0] = (uchar)(idx);
  key[1] = (uchar)(idx >> 8);
  key[2] = (uchar)(idx >> 16);
  key[3] = (uchar)(idx >> 24);

  uchar *S = sbuf + (uint)get_local_id(0) * STRIDE;
  #pragma unroll
  for (int i = 0; i < 256; i++) S[i] = (uchar)i;

  int j = 0;
  #pragma unroll 8
  for (int i = 0; i < 256; i++)
  {
    uchar si = S[i];
    j = (j + si + key[i & 3]) & 255;
    S[i] = S[j];
    S[j] = si;
  }

  int i2 = 0; j = 0;
  uint ok = 1;
  #pragma unroll 1
  for (uint k = 0; k < rnglen; k++)
  {
    i2 = (i2 + 1) & 255;
    uchar si = S[i2];
    j = (j + si) & 255;
    S[i2] = S[j];
    S[j] = si;
    uchar out = S[(S[i2] + S[j]) & 255];
    if (out != target[k]) { ok = 0; break; }
  }
  if (ok)
  {
    found[0] = 1;
    found[1] = key[0]; found[2] = key[1]; found[3] = key[2]; found[4] = key[3];
  }
}
""" % STRIDE

def run(wg, target, rnglen, chunk=1<<24, limit=KS, kernel=KERNEL):
    dev = list_devices()[0]
    runner = KernelRunner(dev, kernel, "crack4")
    target_buf = runner.buffer(bytes(target))
    found_buf = runner.buffer(b"\x00"*32, readonly=False)
    t0 = time.perf_counter()
    base = 0
    while base < limit:
        n = min(chunk, limit-base)
        runner.set_mem_arg(0, target_buf)
        runner.set_scalar_arg(1, base, ctypes.c_ulonglong)
        runner.set_scalar_arg(2, limit, ctypes.c_ulonglong)
        runner.set_scalar_arg(3, rnglen, ctypes.c_uint)
        runner.set_mem_arg(4, found_buf)
        runner.set_local_arg(5, wg*STRIDE)
        runner.launch(n, wg)
        runner.finish()
        base += n
    dt = time.perf_counter()-t0
    found = runner.read(found_buf, 32)
    return dt, found

if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv)>1 else "scan"
    import os
    t1 = list(bytes.fromhex(os.environ.get("RC4_TARGET", "deadbeef0123456789ab")))
    itu = [0x35,0x75,0xf5,0x22,0x5e,0x93,0x5e,0x77,0x21,0x58]
    if mode == "scan":
        for wg in (32,64,128):
            dt,found = run(wg, t1, 10, chunk=1<<24, limit=1<<28)
            print(json.dumps({"wg":wg,"keys":1<<28,"s":round(dt,4),"Mkeys_s":round((1<<28)/dt/1e6,2),"found":found[0]}), flush=True)
    elif mode == "full":
        wg = int(sys.argv[2]) if len(sys.argv)>2 else 64
        rnglen = int(sys.argv[3]) if len(sys.argv)>3 else 10
        reps = int(sys.argv[4]) if len(sys.argv)>4 else 2
        for r in range(reps):
            dt,found = run(wg, t1, rnglen, chunk=1<<24, limit=KS)
            print(json.dumps({"wg":wg,"rnglen":rnglen,"rep":r+1,"keys":KS,"s":round(dt,4),"Mkeys_s":round(KS/dt/1e6,2),"found":found[0]}), flush=True)
    elif mode == "check":
        wg = int(sys.argv[2]) if len(sys.argv)>2 else 64
        dt,found = run(wg, itu, 10, chunk=1<<24, limit=KS)
        print(json.dumps({"wg":wg,"check":"ITU!","s":round(dt,4),"Mkeys_s":round(KS/dt/1e6,2),"found":found[0],"key":list(found[1:5])}), flush=True)
