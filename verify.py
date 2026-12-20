# SPDX-License-Identifier: GPL-3.0-or-later
import sys, plistlib, struct, zipfile, hashlib
from pathlib import Path
def require(ok,why):
    if not ok: raise SystemExit(why)
p=Path(sys.argv[1])
with zipfile.ZipFile(p) as z:
    require(z.testzip() is None,'Bad archive')
    base='Payload/GPUBench.app/'
    info=plistlib.loads(z.read(base+'Info.plist'))
    require(info['CFBundleExecutable']=='GPUBench','Wrong executable')
    data=z.read(base+'GPUBench')
    require(struct.unpack_from('<III',data)[:2]==(0xfeedfacf,0x100000c),'Expected thin arm64')
    n,size=struct.unpack_from('<II',data,16)
    off=32
    for i in range(n):
        cmd,sz=struct.unpack_from('<II',data,off)
        require(8<=sz<=len(data)-off,'Invalid Mach-O')
        if cmd in (0x21,0x2c):
            require(sz>=20 and struct.unpack_from('<I',data,off+16)[0]==0,'Encrypted')
        off+=sz
    require(off==size+32,'Invalid Mach-O header')
    lib=z.read(base+'default.metallib')
    require(lib[:4]==b'MTLB','No Metal library')
    for n in (b'fma_fp32',b'fma_fp16',b'copy_bw'):
        require(n+b'\0' in lib,'Missing kernel '+n.decode())
    print(info['CFBundleIdentifier'],'arm64, unencrypted, 3 kernel names present',hashlib.sha256(p.read_bytes()).hexdigest())
