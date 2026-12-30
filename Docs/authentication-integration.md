# Authentication integration

The app reads the API origin from the `FINDR_API_BASE_URL` Xcode build setting. Set it in the selected `.xcconfig` or scheme configuration, for example `https://api.example.com`. The client appends `/api/v1` to that origin. The value is intentionally not committed because this repository does not define a deployment host.

`FINDRSessionController` owns the app session. It keeps the access token in memory and stores only the rotating refresh token in Keychain with device-only accessibility. Call `restoreSession()` at launch to refresh an existing session. Authenticated requests should use `sendAuthorized(_:)`; it adds the access token and retries once after a 401 with a rotated refresh token. A rejected refresh token clears local session state. Network errors retain the refresh token so the app can retry later.

The controller accepts provider ID tokens for Apple, Google, and Kakao. Apple Sign In is connected to the backend; the Apple developer App ID must have Sign in with Apple enabled for the entitlement to work. Google and Kakao buttons remain unavailable until their SDKs and app keys are configured. The backend contract also records APP and WEB session transport as an unresolved integration detail.

When an authenticated session exists, the app loads and saves the server profile fields `birthYear`, `region`, `status`, and `interests`. The current profile API has no `name`, `opportunityTypes`, or owned-condition fields, so those values remain local to the app.
