"""Recover the 15 embedded BuiltInArt table entries from the pinned public release."""
from hashlib import sha256
from io import BytesIO
from pathlib import Path
from struct import unpack_from
from sys import argv
from zipfile import ZipFile
from PIL import Image

src, dest = map(Path, argv[1:])
if sha256(src.read_bytes()).hexdigest() != '281c3ba81dd62e3da9f3da6f2d35198940c6c3fbbe8a83913b905ff3a3feba62':
    raise SystemExit('Expected FullDex v1.9.3 device IPA')
with ZipFile(src) as z:
    data = z.read('Payload/Pokemon Fulldex.app/pokemon-ds-wide')
dest.mkdir(parents=True, exist_ok=True)
# Offset in this exact binary, array of {code, data, size}. The low 32 bits
# of each chained pointer are the image-relative offsets in __TEXT.
for i, code in enumerate('IRBO IRAO IREO IRDO IPKE IPGE CPUE ADAE APAE EKJA EK2A ECRA ECLA A2AA A2BA'.split()):
    name, start, size = unpack_from('<I4xI4xQ', data, 49328808 + 24*i)
    image = data[start:start+size]
    assert data[name:name+5] == code.encode()+b'\0' and len(image) == size
    with Image.open(BytesIO(image)) as im:
        assert im.format == 'JPEG'
        im.verify()
    (dest / (code+'.jpg')).write_bytes(image)
    print(code, sha256(image).hexdigest())
