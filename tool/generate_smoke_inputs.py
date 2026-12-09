#!/usr/bin/env python3
"""Bundle only the retained M0 inputs used by the Rust viewer smoke."""

import hashlib
import json
from pathlib import Path


baseline = Path(__file__).resolve().parents[1] / 'migration/baseline'
subset = {}
for kind in ('parameters', 'presets'):
    source = (baseline / f'{kind}.json').read_bytes()
    records = json.loads(source)['payload']['records']
    subset[kind] = {
        'records': {
            module_id: next(record for record in records if record['module_id'] == module_id)
            for module_id in ('mandelbrot', 'mandelbulb')
        },
        'source_sha256': hashlib.sha256(source).hexdigest(),
    }
    # The subset places the objects at the same depth as the retained array.
    # Refuse to emit a record if re-encoding changes any of its original bytes.
    for record in subset[kind]['records'].values():
        lines = json.dumps(record, ensure_ascii=False, indent=2, sort_keys=True).split('\n')
        encoded = '\n'.join('      ' + line for line in lines).encode('utf-8')
        if encoded not in source:
            raise ValueError(f'{kind}/{record["module_id"]}: retained record bytes differ')

output = json.dumps(subset, ensure_ascii=False, indent=2, sort_keys=True) + '\n'
(baseline / 'reference-renders/smoke-inputs.json').write_bytes(output.encode('utf-8'))
