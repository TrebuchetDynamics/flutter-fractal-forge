# Share links

Share links reopen a fractal with its saved view and parameters. Shared web links use a compact `p` payload; the web address bar uses readable `param.*` values that can be inspected or edited and reloaded.

## Limits

| What is measured | Maximum |
| --- | ---: |
| Entire link, including its host, path, and query | 4096 characters |
| `p` query value, before base64 decoding | 3000 characters |
| Module parameters in `p` and `param.*` combined, before applying overrides | 128 entries |
| Any decoded string parameter value | 256 characters |

These limits are inclusive. A link that exceeds any limit is ignored without a message on screen, just like an unparsable link. None of its state is applied or truncated, and one `deeplink` warning names the exceeded limit. If an edited link is too large, remove unnecessary additions or reopen the original share link.
