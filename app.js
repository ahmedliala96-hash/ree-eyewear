(() => {
  const cfg=window.REE_CONFIG;
  const db=window.supabase.createClient(cfg.SUPABASE_URL,cfg.SUPABASE_ANON_KEY);
  const $=id=>document.getElementById(id);
  let products=[],cart=JSON.parse(localStorage.getItem("ree-cart")||"{}");
  const money=n=>new Intl.NumberFormat("ar-EG",{maximumFractionDigits:2}).format(Number(n)||0)+" ج.م";
  const safe=s=>String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
  const persist=()=>{localStorage.setItem("ree-cart",JSON.stringify(cart));renderCart()};
  const productById=id=>products.find(p=>p.id===id);
  function renderProducts(){
    const grid=$("productGrid");
    if(!products.length){grid.innerHTML='<div class="loading">المجموعة الجديدة قيد التجهيز. تابعي المتجر قريبًا.</div>';return}
    grid.innerHTML=products.map(p=>'<article class="product-card"><div class="product-image">'+(p.image_url?'<img loading="lazy" src="'+safe(p.image_url)+'" alt="'+safe(p.name)+'">':'<div class="product-placeholder">RÉE</div>')+'</div><div class="product-info"><div><h3>'+safe(p.name)+'</h3><p>'+safe(p.description||"")+'</p></div><span class="price">'+money(p.price)+'</span></div><button class="add-btn" data-add="'+p.id+'">أضيفي للسلة +</button></article>').join("");
    grid.querySelectorAll("[data-add]").forEach(b=>b.addEventListener("click",()=>{const id=b.dataset.add;cart[id]=(cart[id]||0)+1;persist();openCart()}));
  }
  async function loadProducts(){
    const {data,error}=await db.from("products").select("id,name,description,price,category,image_url,active").eq("active",true).order("created_at",{ascending:false});
    if(error){$("productGrid").innerHTML='<div class="loading">تعذر تحميل المنتجات حاليًا. حاولي تحديث الصفحة.</div>';console.error(error);return}
    products=data||[];renderProducts();renderCart();
  }
  function renderCart(){
    const entries=Object.entries(cart).map(([id,q])=>({p:productById(id),id,q})).filter(x=>x.p&&x.q>0);
    const count=entries.reduce((s,x)=>s+x.q,0),total=entries.reduce((s,x)=>s+Number(x.p.price)*x.q,0);
    $("cartCount").textContent=count;$("cartTotal").textContent=money(total);$("checkoutTotal").textContent=money(total);
    $("cartItems").innerHTML=entries.length?entries.map(({p,id,q})=>'<div class="cart-row">'+(p.image_url?'<img src="'+safe(p.image_url)+'" alt="">':'<div class="product-placeholder">RÉE</div>')+'<div><h4>'+safe(p.name)+'</h4><small>'+money(p.price)+'</small><div class="qty"><button data-dec="'+id+'">−</button><b>'+q+'</b><button data-inc="'+id+'">+</button></div></div><button class="remove" data-remove="'+id+'">حذف</button></div>').join(""):'<p class="muted">السلة فارغة حاليًا.</p>';
    $("cartItems").querySelectorAll("[data-inc]").forEach(b=>b.onclick=()=>{cart[b.dataset.inc]=(cart[b.dataset.inc]||0)+1;persist()});
    $("cartItems").querySelectorAll("[data-dec]").forEach(b=>b.onclick=()=>{const id=b.dataset.dec;cart[id]--;if(cart[id]<=0)delete cart[id];persist()});
    $("cartItems").querySelectorAll("[data-remove]").forEach(b=>b.onclick=()=>{delete cart[b.dataset.remove];persist()});
    $("checkoutBtn").disabled=!entries.length;
  }
  function openCart(){$("cartDrawer").classList.add("open");$("overlay").classList.add("show")}
  function closeCart(){$("cartDrawer").classList.remove("open");$("overlay").classList.remove("show")}
  $("openCart").onclick=openCart;$("closeCart").onclick=closeCart;$("overlay").onclick=closeCart;
  $("checkoutBtn").onclick=()=>{closeCart();$("checkoutMessage").textContent="";$("checkoutDialog").showModal()};
  $("closeCheckout").onclick=()=>$("checkoutDialog").close();
  $("checkoutForm").addEventListener("submit",async e=>{
    e.preventDefault();const btn=$("submitOrder"),msg=$("checkoutMessage");btn.disabled=true;btn.textContent="جارٍ إرسال الطلب...";
    try{
      const entries=Object.entries(cart).map(([id,q])=>({p:productById(id),q})).filter(x=>x.p&&Number.isInteger(x.q)&&x.q>0);
      if(!entries.length)throw new Error("السلة فارغة.");
      if(entries.some(x=>x.q>20))throw new Error("الحد الأقصى 20 قطعة من كل منتج.");
      const f=new FormData(e.currentTarget);
      const {data,error}=await db.rpc("create_order",{
        p_customer_name:f.get("customer_name").trim(),
        p_phone:f.get("phone").trim(),
        p_address:f.get("address").trim(),
        p_notes:f.get("notes").trim()||null,
        p_items:entries.map(x=>({product_id:x.p.id,quantity:x.q}))
      });
      if(error)throw error;
      const order=Array.isArray(data)?data[0]:data;
      if(!order?.order_number)throw new Error("لم يصل تأكيد الطلب. تواصلي مع المتجر قبل إعادة المحاولة.");
      cart={};persist();e.currentTarget.reset();msg.className="form-message success";msg.textContent="تم استلام طلبك بنجاح. رقم الطلب: "+order.order_number+" — الإجمالي: "+money(order.total)+" — شكرًا لاختيارك RÉE.";
      btn.textContent="تم إرسال الطلب";setTimeout(()=>$("checkoutDialog").close(),5000);
    }catch(err){console.error(err);msg.className="form-message";msg.textContent=err.message||"تعذر إرسال الطلب. حاولي مرة أخرى."}
    finally{btn.disabled=false;if(btn.textContent!=="تم إرسال الطلب")btn.textContent="تأكيد الطلب"}
  });
  const menuToggle=$("menuToggle"),mainNav=$("mainNav");
  if(menuToggle&&mainNav){menuToggle.addEventListener("click",()=>mainNav.classList.toggle("open"));mainNav.querySelectorAll("a").forEach(a=>a.addEventListener("click",()=>mainNav.classList.remove("open")));}
  $("year").textContent=new Date().getFullYear();loadProducts();
})();