# Static APK inspection

Input: `C:\Users\Asus\Downloads\MSRTCN.apk` (28,759,928 bytes).

Inspection used ZIP entry enumeration, printable DEX strings and Android SDK `aapt2 dump badging`. The app has not been executed in an emulator. This is a preliminary static assessment, not a complete reverse engineering of its screens or network protocol.

## Confirmed from the supplied binary

- Application label: MSRTCN
- Package: com.itms_consumer.msrtc.msrtc
- Version name: 85-msrtc; version code: 85
- Launch activity: com.itms_consumer.MainActivity
- Minimum Android SDK: 32; target SDK: 36
- AndroidX Compose dependencies and native DEX files are present. This does not establish that every screen uses Compose.
- Permissions include internet, camera, notifications, NFC, phone state and advertising-related permissions. Presence does not establish when or whether each permission is requested at runtime.
- App strings include navigation names SearchBus and SearchBusHelper, and a boardingPoint field.
- Configuration references: https://app.msrtcors.com/msrtc/configTransport.xml and https://d21exhls3twf7i.cloudfront.net/msrtc/msrtcv2.json
- FAQ/privacy references: https://app.msrtcors.com/msrtc/faq.html and https://app.msrtcors.com/msrtc/privacy.html
- Strings associated with Cashfree, Easebuzz and Paytm payment integrations are present. Some test/UAT references are also present. Their presence does not prove that these providers are active in production.

## Public booking portal

The public reservation page at https://npublic.msrtcors.com/reservation-home exposes departure, destination and travel-date fields. MSRTC's public website also links to e-ticket reservation. BusBook opens the reservation home page in the external browser. No route-prefill contract has been verified.

References checked during implementation:
- https://msrtc.innowave.co.in/GeneralPages/HomeE.aspx
- https://npublic.msrtcors.com/reservation-home?deviceType=browser&faces-redirect=true
- https://play.google.com/store/apps/details?id=com.itms_consumer.msrtc.msrtc

The two APK configuration URLs could not be retrieved through the browsing tool. No private endpoints, tokens, request signing scheme, supported third-party API, session transfer or payment callback behavior has been established. The bundled SDK URLs must not be treated as integration instructions.

## Next investigation

Run the original application on a compatible Android device to document each screen, TalkBack behavior, login requirements, booking transitions and failure states. Establish a supported integration or documented route handoff before replacing the portal's live search and seat flow. Test the actual browser/payment return journey on an Android device before distribution.
