RÉE Eyewear — إعداد الموقع والنشر

الموقع واجهة ثابتة على GitHub Pages، والمنتجات والطلبات والصور وتسجيل دخول الإدارة على Supabase.

إعداد قاعدة البيانات:
1. افتحي مشروع Supabase المرتبط بالموقع.
2. افتحي SQL Editor وشغّلي ملف schema.sql كاملًا.
3. من Authentication ثم Users أنشئي مستخدم الإدارة بالبريد وكلمة المرور.
4. انسخي User UID للمستخدم.
5. في SQL Editor نفّذي: insert into public.admin_users(user_id) values ('USER-UID-HERE'); مع استبدال القيمة بالـ UID الحقيقي.
6. تأكدي أن config.js يحتوي Project URL والمفتاح العام Publishable/anon الصحيحين، واسم Storage Bucket هو product-images. لا تضعي service_role أو كلمة مرور قاعدة البيانات في ملفات الموقع.

لوحة الإدارة:
افتحي admin.html وسجّلي الدخول ببريد مستخدم Supabase الذي أُضيف إلى admin_users. يمكن إضافة وتعديل وحذف المنتجات ورفع الصور، ومراجعة الطلبات وتغيير حالتها.

النشر:
المستودع يستخدم GitHub Actions لنشر GitHub Pages من فرع main. من Settings ثم Pages اختاري GitHub Actions كمصدر النشر، ثم راجعي تبويب Actions للتأكد من نجاح Deploy.

الأمان:
أسعار الطلبات تُحسب داخل دالة قاعدة البيانات create_order، ولا يتم الوثوق بسعر المتصفح. سياسات RLS تمنع الزوار من تعديل المنتجات أو الاطلاع على الطلبات. المفتاح العام فقط مسموح في config.js؛ مفاتيح الخدمة السرية لا توضع أبدًا في GitHub Pages.