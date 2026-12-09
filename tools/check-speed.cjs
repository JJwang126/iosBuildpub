const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const root = path.resolve(__dirname, '..');
const read = name => fs.readFileSync(path.join(root, 'PokeCatch', name), 'utf8');
const swift = read('GameSpeedAdapter.swift');
const literal = /"(?:[^"\\]|\\.)*"/;
const getString = name => JSON.parse(swift.match(new RegExp('(?:let|var) ' + name + ' = (' + literal.source + ')'))[1]);
const original = getString('original');
const replacement = getString('replacement');
const adapt = source => source.split(original).length === 2
    ? 'window.__POKECATCH_NATIVE_SPEED_READY__=true;\n' + source.replace(original, replacement) : null;
assert.equal(adapt('unknown game'), null);
assert.equal(adapt(original + original), null);
const source = process.argv[2] ? fs.readFileSync(process.argv[2], 'utf8') :
    'function io(i = ensure()) {\n const y = +i?.speed || 1;\n ' + original + '\n  }';
const adapted = adapt(source);
assert.ok(adapted, 'known unique speed expression must match');
new vm.Script(adapted);
const start = adapted.indexOf('function io(i = ensure())');
const end = adapted.indexOf('\n  }', start) + 4;
assert.ok(start >= 0 && end > start);
const context = vm.createContext({window: {}, config: {SPEEDS: [1, 4]}, co: false,
    bo: value => value === 4 ? 2.5 : value, ensure: () => ({speed: 4}),
    location: {protocol: 'https:', hostname: 'cqmth.asia'}});
vm.runInContext(adapted.slice(start, end), context);
assert.equal(vm.runInContext('io()', context), 2.5);
const helper = read('game-speed.js');
const apply = (speed, enabled) => vm.runInContext(helper
    .replace('__POKECATCH_INITIAL_SPEED__', String(speed))
    .replace('__POKECATCH_ENABLED__', String(enabled)), context);
context.window.__POKECATCH_NATIVE_SPEED_READY__ = true;
for (const speed of [1, 5, 10, 15, 20]) {
    assert.equal(apply(speed, true), true);
    assert.equal(vm.runInContext('io({speed:1})', context), speed);
    assert.equal(vm.runInContext('io({speed:4})', context), speed);
    apply(speed, false);
    assert.equal(vm.runInContext('io({speed:1})', context), 1);
    assert.equal(vm.runInContext('io({speed:4})', context), 2.5);
}
assert.equal(vm.runInContext('window.__POKECATCH_SPEED_V1__.setSpeed(99)', context), false);
assert.ok(!helper.includes('Date.now') && !helper.includes('requestAnimationFrame'));
context.location.hostname = 'pokecatch-online.app';
delete context.window.__POKECATCH_SPEED_V1__;
assert.equal(apply(20, true), undefined);
assert.equal(context.window.__POKECATCH_SPEED_V1__, undefined);

// Model the two DOM setters used by the live boot.js without making network requests.
class Element {
    setAttribute(name, value) {
        this[String(name).toLowerCase() === 'src' ? '_src' : name] = String(value);
    }
}
class HTMLScriptElement extends Element {
    constructor() { super(); this.listeners = []; this.integrity = ''; }
    addEventListener(name, handler) { this.listeners.push(handler); }
    removeEventListener(name, handler) { this.listeners = this.listeners.filter(x => x !== handler); }
}
Object.defineProperty(HTMLScriptElement.prototype, 'src', {
    configurable: true, enumerable: true,
    get() { return this._src; }, set(value) { this._src = String(value); }
});
const loader = vm.createContext({Element, HTMLScriptElement, URL,
    document: {baseURI: 'https://cqmth.asia/'},
    location: {protocol: 'https:', hostname: 'cqmth.asia'}});
vm.runInContext(read('script-loader.js'), loader);
const script = new HTMLScriptElement();
script.src = '/bundle/app.6cf4932077.js?v=123';
assert.equal(script.src, 'pokecatch-script://cqmth.asia/bundle/app.6cf4932077.js?v=123');
let stopped = false;
script.listeners[0]({stopImmediatePropagation() { stopped = true; }});
assert.ok(stopped);
assert.equal(script.src, 'https://cqmth.asia/bundle/app.6cf4932077.js?v=123');
assert.equal(script.listeners.length, 0, 'fallback must retry original only once');
const attributeScript = new HTMLScriptElement();
attributeScript.setAttribute('SRC', '/bundle/app.a123.js');
assert.equal(attributeScript.src, 'pokecatch-script://cqmth.asia/bundle/app.a123.js');
for (const address of ['/boot.js', '/bundle/vendor.js', 'https://other.example/bundle/app.a123.js',
    'https://cqmth.asia:8443/bundle/app.a123.js']) {
    const unchanged = new HTMLScriptElement(); unchanged.src = address;
    assert.equal(unchanged.src, address);
}
const signed = new HTMLScriptElement(); signed.integrity = 'sha256-example';
signed.src = '/bundle/app.a123.js';
assert.equal(signed.src, '/bundle/app.a123.js');
console.log('PASS: speed function 1/5/10/15/20; off restores native 1x/3x; international origin excluded; loader setters, allowlist, integrity preservation and original-script fallback.');
console.log(process.argv[2] ? 'Parsed and exercised the supplied full game bundle.' : 'Used the known speed-function fixture.');
console.log('NOT RUN: WebKit resource loading, CSP, Xcode compilation or iPhone gameplay.');
