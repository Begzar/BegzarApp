# Scratchpad

## English

Scratchpad (Settings → Advanced) lets you build your own connection path, called a chain, out of several steps, called hops. Your traffic passes through each hop in order before it reaches the internet. A hop can be a Begzar server (Free or Premium), Cloudflare WARP, WARP over MASQUE, or Psiphon, and you can mix them as you like: for example, WARP first and a Begzar server after it, so a network that blocks one still lets the other through. Tap a hop to change its options, such as the server location or Psiphon's exit country, and drag chains to set the order they are tried in. When you connect, Begzar tries your first chain and moves to the next one if it fails. A few hops cannot follow each other: Psiphon carries only TCP, so WARP, and MASQUE over HTTP/3, cannot come after it, and a chain holds one Psiphon hop. The app tells you when a chain cannot run, and why. Each hop adds a little delay, so a short chain is usually faster. Turn Scratchpad off to go back to the normal one-tap connect.

## فارسی

<div dir="rtl">

اسکرچ‌پد (تنظیمات ← پیشرفته) به شما اجازه می‌دهد مسیر اتصال خودتان را بسازید؛ زنجیره‌ای از چند مرحله که ترافیک شما به ترتیب از همه آن‌ها می‌گذرد و بعد به اینترنت می‌رسد. هر مرحله می‌تواند یک سرور بگذر (رایگان یا پریمیوم)، WARP کلادفلر، WARP روی MASQUE یا سایفون باشد و می‌توانید آن‌ها را هر طور که بخواهید کنار هم بگذارید؛ مثلاً اول WARP و بعد یک سرور بگذر، تا اگر شبکه یکی را بست، دیگری راه را باز نگه دارد. با زدن روی هر مرحله گزینه‌هایش را عوض کنید، مثل مکان سرور یا کشور خروجی سایفون، و با کشیدن زنجیره‌ها ترتیب امتحان شدنشان را تعیین کنید. هنگام اتصال، بگذر اول زنجیره اول را امتحان می‌کند و اگر وصل نشد سراغ بعدی می‌رود. چند مرحله نمی‌توانند پشت سر هم بیایند: سایفون فقط TCP را حمل می‌کند، پس WARP و MASQUE روی HTTP/3 نمی‌توانند بعد از آن بیایند، و هر زنجیره فقط یک مرحله سایفون دارد. اگر زنجیره‌ای قابل اجرا نباشد، برنامه دلیلش را به شما می‌گوید. هر مرحله کمی تأخیر اضافه می‌کند، پس زنجیره کوتاه‌تر معمولاً سریع‌تر است. برای برگشت به اتصال معمولی با یک ضربه، اسکرچ‌پد را خاموش کنید.

</div>
