import re


def align_word_timings(
    script_text: str,
    raw_boundaries: list[tuple[str, int, int]],
) -> list[dict]:
    """Maps Edge TTS WordBoundary tokens onto exact character spans inside script_text."""
    aligned: list[dict] = []
    lower_script = script_text.lower()
    cursor = 0
    script_len = len(script_text)

    for word, offset_ms, duration_ms in raw_boundaries:
        token = word.strip()
        if not token:
            continue

        lower_token = token.lower()
        idx = lower_script.find(lower_token, cursor)
        if idx == -1:
            alpha = re.sub(r"[^\w']", "", lower_token)
            if alpha:
                idx = lower_script.find(alpha, cursor)
                if idx != -1:
                    end_idx = min(script_len, idx + len(alpha))
                    cursor = end_idx
                    aligned.append(
                        {
                            "text": token,
                            "offsetMs": offset_ms,
                            "durationMs": duration_ms,
                            "charStart": idx,
                            "charEnd": end_idx,
                        }
                    )
                    continue

            aligned.append(
                {
                    "text": token,
                    "offsetMs": offset_ms,
                    "durationMs": duration_ms,
                    "charStart": min(cursor, max(0, script_len - 1)),
                    "charEnd": min(cursor + len(token), script_len),
                }
            )
            continue

        end_idx = min(script_len, idx + len(token))
        cursor = end_idx
        aligned.append(
            {
                "text": token,
                "offsetMs": offset_ms,
                "durationMs": duration_ms,
                "charStart": idx,
                "charEnd": end_idx,
            }
        )

    return aligned
