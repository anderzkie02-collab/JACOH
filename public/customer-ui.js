(() => {
  const esc = value => String(value ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
  let menuNumber = 0;
  function menu() {
    const id = "customer-menu-" + (++menuNumber);
    return '<div class="customer-menu"><button type="button" class="icon-button account-button" data-account-toggle aria-label="Open account menu" aria-expanded="false" aria-controls="' + id + '"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="8" r="3.5"></circle><path d="M4.5 20c.8-3.3 3.5-5.2 7.5-5.2s6.7 1.9 7.5 5.2"></path></svg></button><nav id="' + id + '" class="customer-menu-links" aria-label="Customer account" hidden><a href="/account?tab=settings">My Account</a><a href="/customer-inquiries">Inquiries</a><a href="/account?tab=orders">My Orders</a><button type="button" data-account-signout>Sign Out</button></nav></div>';
  }
  function closeMenus(except) {
    document.querySelectorAll(".customer-menu").forEach(wrapper => {
      if (wrapper === except) return;
      wrapper.querySelector("nav").hidden = true;
      wrapper.querySelector("button").setAttribute("aria-expanded", "false");
    });
  }
  document.addEventListener("click", async event => {
    const signout = event.target.closest("[data-account-signout]");
    if (signout) {
      event.preventDefault();
      if (signout.disabled) return;
      signout.disabled = true;
      signout.textContent = "Signing out…";
      try {
        await window.JacohAPI.request("/api/auth/logout", { method: "POST", body: "{}" });
        location.assign("/");
      } catch {
        signout.disabled = false;
        signout.textContent = "Sign Out";
        window.alert("Unable to sign out. Please try again.");
      }
      return;
    }
    const button = event.target.closest("[data-account-toggle]");
    if (!button) { if (!event.target.closest(".customer-menu")) closeMenus(); return; }
    const wrapper = button.closest(".customer-menu"), links = wrapper.querySelector("nav");
    if (!links.hidden) { closeMenus(); return; }
    button.disabled = true;
    try {
      const { user } = await window.JacohAPI.request("/api/auth/me");
      if (user.accountType !== "customer") { location.assign(user.accountType === "owner" ? "/owner" : "/seller"); return; }
      if (!button.isConnected) return;
      closeMenus(wrapper);
      links.hidden = false; button.setAttribute("aria-expanded", "true");
    } catch (error) {
      if (error.status === 401) location.assign("/sign-in");
      else window.alert("Your account could not be loaded. Please try again.");
    } finally { button.disabled = false; }
  });
  document.addEventListener("keydown", event => {
    const wrapper = event.target.closest(".customer-menu");
    if (event.key === "Escape" && wrapper) { closeMenus(); wrapper.querySelector("button").focus(); }
    if (event.key === "ArrowDown" && wrapper && !wrapper.querySelector("nav").hidden) {
      event.preventDefault(); wrapper.querySelector("a").focus();
    }
  });
  document.addEventListener("focusin", event => { if (!event.target.closest(".customer-menu")) closeMenus(); });

  function normalizePhone(value) {
    let digits = String(value || "").replace(/\D/g, "");
    if (digits.length === 12 && digits.startsWith("63")) digits = "0" + digits.slice(2);
    return digits.slice(0, 11);
  }
  document.addEventListener("input", event => {
    if (event.target.matches("[data-phone]")) event.target.value = normalizePhone(event.target.value);
  });
  const cache = new Map();
  async function getJson(url) {
    if (!cache.has(url)) cache.set(url, fetch(url).then(response => {
      if (!response.ok) throw new Error("Address list unavailable.");
      return response.json();
    }).catch(error => { cache.delete(url); throw error; }));
    return cache.get(url);
  }
  function areaChoices(index) {
    return index.regions.flatMap(region => [
      ...region.provinces.map(area => ({ ...area, label: area.name })),
      ...region.independent.map(area => ({ ...area, label: area.name + (region.code === "1300000000" ? " (Metro Manila)" : " (independent city/municipality)") }))
    ]).sort((a, b) => a.label.localeCompare(b.label));
  }
  function fill(select, options, placeholder, value = "") {
    select.replaceChildren(new Option(placeholder, ""));
    options.forEach(item => select.add(new Option(item.label || item.name, item.code)));
    select.value = options.some(item => item.code === value) ? value : "";
    select.disabled = !options.length;
  }
  async function mountAddress(form, saved = {}) {
    if (!form) return;
    const host = form.querySelector("[data-address-fields]");
    if (!host || host.dataset.mounted) return;
    host.dataset.mounted = "true";
    const required = host.dataset.required === "true";
    host.innerHTML = '<div class="address-select-grid"><label class="field acct-field"><span>PROVINCE / AREA</span><select name="provinceCode" autocomplete="address-level1" disabled><option value="">Loading provinces…</option></select></label><label class="field acct-field"><span>CITY / MUNICIPALITY</span><select name="cityCode" autocomplete="address-level2" disabled><option value="">Choose province first</option></select></label><label class="field acct-field"><span>BARANGAY</span><select name="barangayCode" autocomplete="address-level3" disabled><option value="">Choose city first</option></select></label></div><small class="address-help">Metro Manila and independent cities are listed under Province / Area. Locations: Philippine Statistics Authority (PSGC), June 2026.</small><p data-address-status role="status" class="address-status"></p><button type="button" data-address-retry hidden>RETRY ADDRESS LIST</button>';
    const province = form.elements.provinceCode, city = form.elements.cityCode, barangay = form.elements.barangayCode;
    const message = host.querySelector("[data-address-status]"), retry = host.querySelector("[data-address-retry]");
    let sequence = 0, currentArea = null;
    function requireSelections() {
      const needed = required || Boolean(province.value || city.value || barangay.value);
      [province, city, barangay].forEach(select => { select.required = needed; });
    }
    function status(text = "", failed = false) { message.textContent = text; retry.hidden = !failed; }
    function setBarangays(selected = "") {
      const item = currentArea?.cities.find(item => item.code === city.value);
      fill(barangay, (item?.barangays || []).map(([code, name, district]) => ({ code, name: name + (district ? " — " + district : "") })), "Choose barangay", selected);
      requireSelections();
    }
    async function loadArea(savedCity = "", savedBarangay = "") {
      const request = ++sequence;
      currentArea = null;
      fill(city, [], "Choose city / municipality"); fill(barangay, [], "Choose city first"); requireSelections();
      if (!province.value) { status(); return; }
      status("Loading cities and barangays…");
      try {
        const data = await getJson("/locations/areas/" + encodeURIComponent(province.value) + ".json");
        if (request !== sequence || !host.isConnected) return;
        currentArea = data;
        fill(city, data.cities, "Choose city / municipality", savedCity);
        setBarangays(savedBarangay); status();
      } catch {
        if (request === sequence) status("Unable to load the address list. Please retry before saving.", true);
      }
    }
    async function initialize() {
      status("Loading provinces…");
      try {
        const data = await getJson("/locations/index.json");
        if (!host.isConnected) return;
        fill(province, areaChoices(data), "Choose province / area", saved.provinceCode || "");
        requireSelections();
        await loadArea(saved.cityCode || "", saved.barangayCode || "");
      } catch { status("Unable to load provinces. Please retry before saving.", true); }
    }
    province.addEventListener("change", () => loadArea());
    city.addEventListener("change", () => { setBarangays(); status(); });
    retry.addEventListener("click", () => province.disabled ? initialize() : loadArea(city.value, barangay.value));
    form.addEventListener("reset", () => {
      ++sequence;
      setTimeout(() => {
        province.value = ""; currentArea = null;
        fill(city, [], "Choose province first"); fill(barangay, [], "Choose city first");
        requireSelections(); status();
      }, 0);
    });
    // Disabled loading selects do not participate in native validation: block incomplete addresses explicitly.
    form.addEventListener("submit", event => {
      if ((required || province.value) && (!province.value || !city.value || !barangay.value || !currentArea)) {
        event.preventDefault(); event.stopImmediatePropagation();
        status("Choose your province, city / municipality, and barangay before continuing.");
        host.scrollIntoView({ block: "center", behavior: "smooth" });
      }
    }, true);
    await initialize();
  }
  window.JacohCustomer = { menu, mountAddress, normalizePhone };
  document.querySelectorAll("[data-account-menu-host]").forEach(host => { host.innerHTML = menu(); });
})();
