"""These functions run, but their decisions need repair. Read SCHEMA_CONTRACT.md."""


def classify_member(context):
    """Classify a batch member's current state from its catalogue and file evidence."""
    if context.get('active_attempt'):
        return {'state': 'unresolved', 'reason': 'Execution is still recorded as active'}
    if context.get('verified_result'):
        return {'state': 'complete', 'reason': 'Output verified'}
    if context.get('validation_error'):
        return {'state': 'failed', 'reason': f"Validation failed: {context['validation_error']}"}
    if context.get('missing_inputs'):
        missing = ', '.join(context['missing_inputs'])
        return {'state': 'blocked', 'reason': f'Missing required inputs: {missing}'}
    last_attempt = context.get('last_attempt')
    if last_attempt and last_attempt.get('status') == 'failed':
        return {'state': 'failed', 'reason': 'Previous attempt failed; inspect evidence before retrying'}
    if context.get('attempts_used', 0) >= context.get('max_attempts', 0):
        return {'state': 'failed', 'reason': 'Attempt budget exhausted'}
    return {'state': 'ready', 'reason': 'Inputs verified and budget permits an attempt'}


def verify_result(member, evidence):
    """Verify exact request identity, artifact/attempt IDs, size, hash, and verification flags."""
    if not evidence:
        return False
    if evidence.get('request_id') != member.get('request_id'):
        return False
    if not evidence.get('attempt_id') or not evidence.get('artifact_id'):
        return False
    size_bytes = evidence.get('size_bytes')
    actual_size_bytes = evidence.get('actual_size_bytes')
    if not isinstance(size_bytes, int) or size_bytes <= 0 or actual_size_bytes != size_bytes:
        return False
    sha256 = evidence.get('sha256')
    actual_sha256 = evidence.get('actual_sha256')
    if not sha256 or actual_sha256 != sha256:
        return False
    return bool(
        evidence.get('catalogue_link_verified') is True
        and evidence.get('grid_verified') is True
        and evidence.get('provenance_verified') is True
    )


def summarize_batch(rows):
    """Summarize expected members using their newest observation per member_id."""
    states = ('ready', 'complete', 'blocked', 'unresolved', 'failed', 'unobserved')
    counts = {s: 0 for s in states}
    members = {s: [] for s in states}
    latest = {}
    for row in rows:
        mid = row['member_id']
        obs_id = row['observation_id'] if row['observation_id'] is not None else -1
        if mid not in latest or obs_id > latest[mid][0]:
            latest[mid] = (obs_id, row['state'])
    for mid in sorted(latest):
        _, state = latest[mid]
        label = state if state is not None else 'unobserved'
        counts[label] += 1
        members[label].append(mid)
    return {'expected': len(latest), 'counts': counts, 'members': members}
