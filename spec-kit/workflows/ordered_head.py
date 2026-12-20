# Generated from formal/Ordered.lean by just generate-workflows.

def ordered_head(rows: list[tuple[str, bool]]) -> str | None:
    seen: set[str] = set()
    head = None
    rule = {
        (False, False): 'select',
        (False, True): None,
        (True, False): None,
        (True, True): 'out_of_order',
    }
    for key, checked in rows:
        if not isinstance(key, str) or not key.strip() or key in seen:
            raise ValueError('Duplicate or empty task identity')
        if not isinstance(checked, bool):
            raise ValueError('Invalid task status')
        seen.add(key)
        action = rule[head is not None, checked]
        if action == 'out_of_order':
            raise ValueError('Checked after an unfinished task: ' + key)
        if action == 'select':
            head = key
    return head
