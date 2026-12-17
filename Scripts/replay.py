"""Decode exported ECU samples locally using the app's C implementation."""
import argparse, ctypes as ct, subprocess, tempfile, re
from pathlib import Path
class Reading(ct.Structure):
    _fields_=[("valid",ct.c_int),("first",ct.c_double),("second",ct.c_double),
              ("mask",ct.c_int),("meanMinutes",ct.c_int),("meanKm",ct.c_int)]

def replay(path):
    with tempfile.TemporaryDirectory() as tmp:
        lib=Path(tmp)/"decode.so"
        subprocess.run(["cc","-shared","-fPIC",str(Path(__file__).resolve().parents[1]/"Transport/Signals.c"),"-o",str(lib)],check=True)
        core=ct.CDLL(str(lib))
        core.dpf_decode.restype=Reading
        core.dpf_decode.argtypes=[ct.c_uint32,ct.c_char_p]
        core.dpf_codes.argtypes=[ct.c_uint32,ct.c_char_p,ct.POINTER(ct.c_uint16),ct.c_int]
        data=path.read_text(encoding="utf-8-sig").split("DPF-REPLAY-1 ms|request|response")
        if len(data)!=2: raise ValueError("Expected one detailed DPF-REPLAY-1 report")
        for row in data[1].strip().splitlines():
            if not re.fullmatch(r'-?\d+\|[0-9A-F]{2,6}\|[0-9A-F :]{1,180}',row): raise ValueError("Invalid trace")
            ms,cmd,reply=row.split('|')
            code=int(cmd,16)
            raw=reply.encode()
            if code in [3,7,10]:
                words=(ct.c_uint16*31)()
                n=core.dpf_codes(code,raw,words,31)
                out=["PCBU"[w>>14]+f"{w&16383:04X}" for w in words[:n]] if n>=0 else "invalid"
            else:
                r=core.dpf_decode(code,raw)
                out=(r.first,r.second,r.mask,r.meanMinutes,r.meanKm) if r.valid else "rejected"
            print(ms,cmd,reply,out,sep="\t")
if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("report",type=Path)
    replay(parser.parse_args().report)
