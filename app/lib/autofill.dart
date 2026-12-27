import 'dart:convert';

/// JavaScript that types the saved details into the empty fields of an application form.
/// It never submits, never overwrites, and skips password, card and one-time-code fields. Returns how many fields it filled.
String autofillScript(Map<String, dynamic> profile, String coverNote) {
  final name = '${profile['name'] ?? ''}'.trim();
  final parts = name.split(RegExp(r'\s+'));
  final v = {
    ...profile,
    'first': parts.first,
    'last': parts.length > 1 ? parts.sublist(1).join(' ') : '',
    'note': coverNote,
  };
  // "</" can't appear raw if a page ever inlines this.
  return '(${_js.trim()})(${jsonEncode(v).replaceAll('<', r'\u003c')})';
}

const _js = r'''
function (v) {
  var rules = [
    ['first', /first.?name|given.?name|fname/], ['last', /last.?name|surname|family.?name|lname/],
    ['linkedin', /linked.?in/], ['github', /git.?hub/], ['portfolio', /portfolio|personal.?(site|website)|website/],
    ['email', /e-?mail/], ['phone', /phone|mobile|contact.?(no|number)|whats.?app/],
    ['notice', /notice.?period|how soon|available to (join|start)|joining/],
    ['expected', /expected.*(ctc|salary|pay|compensation|stipend)|(salary|ctc|stipend).*expect/],
    ['current', /current.*(ctc|salary|pay|compensation)|present.*(ctc|salary)/],
    ['gradYear', /(graduation|passing|passout|pass.?out).*(year|date)?|year.*(graduation|passing)|\bbatch\b/],
    ['cgpa', /cgpa|gpa|percentage/], ['college', /college|university|institut|school/], ['degree', /degree|qualification|course/],
    ['experience', /(years|total|relevant).*experience|experience.*(years|yrs)/], ['skills', /skills|technologies|tech.?stack/],
    ['note', /cover.?(letter|note)|why (do|are|should)|message|tell us|about you|introduc/],
    ['city', /\bcity\b|current.?location|\blocation\b/],
    ['name', /full.?name|your.?name|candidate.?name|applicant.?name|^\s*name\b|\bname\s*\*?\s*$/]
  ];
  var skip = /password|captcha|otp|one.?time|card|cvv|aadhaar|aadhar|\bpan\b|passport|search|company.?name|father|mother|referr/;
  var n = 0;
  function label(e) {
    var t = [e.name, e.id, e.placeholder, e.getAttribute('aria-label'), e.autocomplete].join(' ');
    var ids = (e.getAttribute('aria-labelledby') || '').split(' ');
    for (var i = 0; i < ids.length; i++) { var l = ids[i] && e.ownerDocument.getElementById(ids[i]); if (l) t = l.textContent + ' ' + t; }
    if (e.labels) for (i = 0; i < e.labels.length; i++) t = e.labels[i].textContent + ' | ' + t;
    return t.replace(/([a-z])([A-Z])/g, '$1 $2').replace(/_/g, ' ').toLowerCase();
  }
  function put(e, val) {
    var w = e.ownerDocument.defaultView, P = e.tagName === 'TEXTAREA' ? w.HTMLTextAreaElement : w.HTMLInputElement;
    Object.getOwnPropertyDescriptor(P.prototype, 'value').set.call(e, val);
    ['input', 'change', 'blur'].forEach(function (k) { e.dispatchEvent(new w.Event(k, { bubbles: true })); });
    if (e.value) { e.style.outline = '2px solid #8FE3B5'; n++; }
  }
  function run(doc) {
    doc.querySelectorAll('input,textarea').forEach(function (e) {
      if (e.disabled || e.readOnly || e.value || !e.getClientRects().length) return;
      if (e.tagName === 'INPUT' && !/^(text|email|tel|url|number|search|)$/.test(e.type)) return;
      var t = label(e);
      if (skip.test(t)) return;
      if (e.type === 'email') t = 'email'; else if (e.type === 'tel') t = 'phone';
      for (var i = 0; i < rules.length; i++) {
        if (!rules[i][1].test(t)) continue;
        var val = String(v[rules[i][0]] || '');
        if (e.type === 'number') val = val.replace(/[^0-9.]/g, '');
        if (rules[i][0] === 'note' && e.tagName !== 'TEXTAREA') return;
        if (val) put(e, val);
        return;
      }
    });
    doc.querySelectorAll('iframe').forEach(function (f) { try { if (f.contentDocument) run(f.contentDocument); } catch (x) {} });
  }
  run(document);
  return n;
}
''';
