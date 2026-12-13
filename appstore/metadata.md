# ElnurTTS — App Store Connect metinleri

App Store'da Azərbaycan dili yok: ana dil **Turkish**; ayrıca **English (U.S.)** ve **Russian** eklenir.

## Genel

| Alan | Değer |
|---|---|
| Name | ElnurTTS |
| Primary Category | Utilities |
| Secondary Category | Productivity |
| Age Rating | Tüm sorulara "None/No" → 4+ |
| Privacy Policy URL | https://github.com/hackerazeri773/qara_qalos/blob/main/PRIVACY.md |
| Support URL | https://github.com/hackerazeri773/qara_qalos/issues |
| App Privacy | "Data Not Collected" |
| Price | Free |

## Fiyat ve dağıtım

Uygulama **ücretsiz**; uygulama içi satın alma ve abonelik **yok**. Etkinleştirme kodlarını görme engelliler topluluğu üyelerine ücretsiz verir (tools/kod-uretici.html).

App Store Connect → Pricing and Availability: Price = **Free (0 USD)**. "In-App Purchases" bölümüne hiçbir şey eklenmez.

## Turkish

**Subtitle (30):** VoiceOver için doğal sesler

**Promotional Text:** Azerbaycanca, Türkçe ve Rusça ElnurTTS sesleri artık iPhone'da: VoiceOver ve tüm ekran okuyucularla.

**Description:**
ElnurTTS, Azerbaycanca, Türkçe ve Rusça konuşan 11 doğal sesi iPhone'unuza sistem sesi olarak ekler. Sesler VoiceOver, Seslendirilen İçerik ve metin okuyan tüm uygulamalarla çalışır.

• Azerbaycanca: Elnur, Gulnar, Banu, Babek
• Türkçe: Ahmet, Fahrettin, Emel, Faruk, Filiz Kompakt
• Rusça: Svetlana, Dimitry
• Otomatik dil geçişi: metindeki Rusça kısımları Rusça sesle okur
• Her dil için ses yüksekliği ve konuşma hızı ayarı
• Sayılar, emojiler ve noktalama Azerbaycanca kurallara göre okunur
• Tamamen çevrimdışı: tüm konuşma cihazınızda üretilir, hiçbir veri gönderilmez

ElnurTTS ücretsizdir ve görme engelli kullanıcılar içindir. Uygulamayı etkinleştirmek için uygulamada görünen cihaz kodunu görme engelliler topluluğuna gönderin; topluluk size ücretsiz bir etkinleştirme kodu verir. Etkinleştirilmemiş uygulamada sesler çalışır, ancak 30 saniyede bir kısa bir hatırlatma okunur.

Gizlilik Politikası: https://github.com/hackerazeri773/qara_qalos/blob/main/PRIVACY.md

ElnurTTS, açık kaynaklı RHVoice konuşma motoru üzerine kuruludur (GNU GPL). Kaynak kod: https://github.com/hackerazeri773/qara_qalos

**Keywords (100):** voiceover,ekran okuyucu,azerbaycanca,azərbaycan,türkçe,ses,tts,konuşma,erişilebilirlik,rhvoice

## English (U.S.)

**Subtitle:** Natural voices for VoiceOver

**Description:**
ElnurTTS adds 11 natural Azerbaijani, Turkish and Russian voices to your iPhone as system voices. They work with VoiceOver, Spoken Content and every app that reads text aloud.

• Azerbaijani: Elnur, Gulnar, Banu, Babek
• Turkish: Ahmet, Fahrettin, Emel, Faruk, Filiz Kompakt
• Russian: Svetlana, Dimitry
• Automatic language switching inside mixed text
• Per-language volume and speech rate
• Fully offline: all speech is generated on your device, nothing is sent anywhere

ElnurTTS is free and made for blind and visually impaired users. To activate it, send the device code shown in the app to the community of the blind; they give you a free activation code. Without activation the voices still work, but a short reminder is spoken every 30 seconds.

Privacy Policy: https://github.com/hackerazeri773/qara_qalos/blob/main/PRIVACY.md

ElnurTTS is built on the open-source RHVoice speech engine (GNU GPL). Source code: https://github.com/hackerazeri773/qara_qalos

**Keywords:** voiceover,screen reader,azerbaijani,turkish,russian,voice,tts,speech,accessibility,rhvoice

## Russian

**Subtitle:** Голоса для VoiceOver

**Description:**
ElnurTTS добавляет в iPhone 11 естественных азербайджанских, турецких и русских голосов в качестве системных. Они работают с VoiceOver, «Проговариванием» и любыми приложениями, которые читают текст вслух.

• Азербайджанские: Elnur, Gulnar, Banu, Babek
• Турецкие: Ahmet, Fahrettin, Emel, Faruk, Filiz Kompakt
• Русские: Svetlana, Dimitry
• Автоматическое переключение языка в смешанном тексте
• Громкость и скорость речи для каждого языка
• Полностью офлайн: речь создаётся на устройстве, никакие данные не передаются

ElnurTTS бесплатен и создан для незрячих и слабовидящих пользователей. Чтобы активировать приложение, отправьте код устройства, показанный в приложении, сообществу незрячих — вам бесплатно выдадут код активации. Без активации голоса работают, но каждые 30 секунд звучит короткое напоминание.

Политика конфиденциальности: https://github.com/hackerazeri773/qara_qalos/blob/main/PRIVACY.md

ElnurTTS основан на открытом речевом движке RHVoice (GNU GPL). Исходный код: https://github.com/hackerazeri773/qara_qalos

**Keywords:** voiceover,экранный диктор,азербайджанский,турецкий,голос,tts,синтез речи,доступность,rhvoice

## App Review notes (English)

ElnurTTS is a speech synthesis provider (AVSpeechSynthesisProviderAudioUnit extension). It adds Azerbaijani, Turkish and Russian voices that the system uses for VoiceOver and Spoken Content.

How to test:
1. Open ElnurTTS once (this registers the voices). The main screen lets you play a sample for every voice; this works without activation.
2. Settings → Accessibility → VoiceOver → Speech → Voice → Türkçe (Azerbaycan) → choose "Gulnar" (or Türkçe → "Ahmet", Русский → "Dimitry"). iOS has no Azerbaijani UI language, so Azerbaijani voices are registered under the tr-AZ locale.
3. Turn on VoiceOver: the screen is read with the selected ElnurTTS voice.

Activation: the app is free and has no purchases of any kind. It is made for blind and visually impaired people; a non-profit community of the blind gives its members a free activation code bound to their device (the app shows a device code, the community signs an activation code for it offline). Nothing is sold inside or outside the app. Without activation the voices keep working (blind users must never lose speech), but a short reminder is spoken every 30 seconds.

Review activation code (valid on any device until <TARİH>):
<KOD BURAYA>

To use it: copy the code, open ElnurTTS, and tap "Paste" (Yapıştır) in the "Aktivləşdirmə" section, or paste it into the text field and tap "Aktivləşdir".

The app collects no data and works fully offline. The speech engine is the open-source RHVoice (GPL); the complete source code is public at https://github.com/hackerazeri773/qara_qalos.
