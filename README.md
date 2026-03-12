# Fix blocked Claude Code

Patch the user agent inside Claude Code binary, so that it won't be blocked by documentation websites like GitBook anymore. Requests are made locally from your IP, but

1. Run the script
2. Restart your applications.
3. Ask Claude to test this:

```
"Go to https://whatmyuseragent.com/ and tell me what user agent string it displays."
```

It should not say `axios` (JavaScript HTTP library) anymore, but instead `Mozilla`.
