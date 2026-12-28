// Run after the Web export with Playwright on NODE_PATH and a local Chrome installation.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { createReadStream, statSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { extname } from 'node:path';

const { chromium } = createRequire(import.meta.url)('playwright');
const root = new URL('../dist/web/', import.meta.url);
const example = fileURLToPath(new URL('../examples/starbot.bvnchar', import.meta.url));
const mime = { '.json':'application/json', '.html':'text/html', '.js':'application/javascript', '.wasm':'application/wasm', '.png':'image/png' };
const server = createServer((req, res) => {
    if (req.url === '/favicon.ico') return res.writeHead(204).end();
    const path = req.url === '/' ? '/index.html' : req.url.split('?')[0];
    if (!/^\/[\w-]+(?:\.[\w-]+)+$/.test(path)) return res.writeHead(404).end();
    const url = new URL(path.slice(1), root);
    const info = statSync(url, {throwIfNoEntry:false});
    if (!info?.isFile()) return res.writeHead(404).end();
    res.writeHead(200, {'Content-Type':mime[extname(path)] || 'application/octet-stream', 'Content-Length':info.size});
    createReadStream(url).pipe(res);
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const browser = await chromium.launch({channel:'chrome', args:['--enable-unsafe-swiftshader']});
try {
    const page = await browser.newPage({
        hasTouch:true, viewport:{width:1120,height:820},
        userAgent:'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36'
    });
    await page.route('https://tt.fengkx.top/**', route => route.fulfill({body:''}));
    page.setDefaultTimeout(20000);
    const errors = [];
    page.on('request', request => {
        if (request.method() !== 'GET' || request.url().includes('.bvnchar')) {
            errors.push('Unexpected request ' + request.method() + ' ' + request.url());
        }
    });
    page.on('response', response => {
        if (response.status() >= 400) errors.push(response.url() + ' ' + response.status());
    });
    page.on('pageerror', error => { errors.push(error.message); console.error(error.message); });
    page.on('console', message => {
        if (message.type() === 'error' || /BOOT_OK|SCRIPT ERROR/.test(message.text())) console.log(message.text().slice(0,250));
        if (/SCRIPT ERROR/.test(message.text())) errors.push(message.text());
    });
    const el = selector => page.locator(selector);
    const tap = selector => el(selector).tap();
    const shot = async name => {
        if (process.env.SCREENSHOTS) await page.screenshot({path:process.env.SCREENSHOTS + '/' + name + '.png'});
    };
    const canvasShot = async name => {
        if (process.env.SCREENSHOTS) await el('#canvas').screenshot({path:process.env.SCREENSHOTS + '/' + name + '.png'});
    };
    await page.goto('http://127.0.0.1:' + server.address().port);
    await el('#mods-toggle:enabled').waitFor({timeout:60000});
    try {
        assert.equal(await el('#mod-dock').count(), 0);
        await el('#mods-toggle').click();
        await el('#mod-manager').waitFor();
        assert.equal(await el('#mod-list input:checked').count(), 0);
        const bundled = fileURLToPath(new URL('../godot/mods/builtin/naiwa.bvnchar', import.meta.url));
        await el('#mods-file').setInputFiles(bundled);
        await el('#mod-list .mod-row button').waitFor();
        assert.equal(await el('#mod-list .mod-row').count(), 1);
        assert.match(await el('#mod-list small').textContent(), /本地/);
        await el('#mod-list .mod-row button').click();
        await el('#mod-list .mod-row button').waitFor({state:'detached'});
        assert.match(await el('#mod-list small').textContent(), /内置/);
        await el('#mod-list input').check();
        await shot('mod-desktop');
        await page.keyboard.press('Escape');
        await el('#mod-manager').waitFor({state:'hidden'});
        await page.setViewportSize({width:375,height:740});
        await tap('#mods-toggle');
        assert.equal(await el('#mod-list input:checked').count(), 0);
        await tap('#mod-list label');
        await el('#mods-file').setInputFiles({name:'bad.bvnchar',mimeType:'application/octet-stream',buffer:Buffer.from('broken')});
        await el('#mod-message[data-error=true]').waitFor();
        await el('#mods-file').setInputFiles(example);
        await el('#mod-list .mod-row:nth-child(2)').waitFor();
        await shot('mod-phone');
        await page.setViewportSize({width:320,height:568});
        assert(await el('#mod-manager').evaluate(dialog => dialog.scrollWidth <= dialog.clientWidth));
        await page.setViewportSize({width:375,height:740});
        assert.equal(await el('#mod-list input:checked').count(), 2);
        await el('#mods-file').setInputFiles(example);
        await el('#mod-message[data-error=true]').waitFor();
        assert.match(await el('#mod-message').textContent(), /ID/);
        assert.equal(await el('#mods-apply').textContent(), '应用');
        assert.equal(await el('#mods-save').count(), 0);
        await tap('#mods-apply');
        await tap('#mods-toggle');
        await tap('#mods-reset');
        await tap('#mods-apply');
        assert.equal(await el('#mods-count').textContent(), '');
        assert.equal(await el('#mod-dock').count(), 0);
        await tap('#mods-toggle');
        for (const label of await el('#mod-list label').all()) await label.tap();
        await page.setViewportSize({width:740,height:375});
        await shot('mod-landscape');
        await page.evaluate(() => {
            const update = window.bvnModsState;
            window.bvnModsState = json => {
                window.selection = JSON.parse(json);
                update(json);
            };
        });
        const phase = async name => {
            await page.waitForFunction(value => window.selection?.phase === value, name, {timeout:45000});
            console.log('Phase', name || 'fight');
        };
        const pick = async (x, y) => {
            const box = await el('#canvas').boundingBox();
            await page.touchscreen.tap(box.x + box.width * x / 600, box.y + box.height * y / 400);
            await page.waitForTimeout(250);
        };
        await tap('#mods-apply');
        await el('#mod-manager').waitFor({state:'hidden'});
        await el('#mods-toggle:enabled').waitFor();
        assert.equal(await page.evaluate(() => window.selection?.phase), undefined);
        const press = async key => {
            await page.keyboard.press(key, {delay:100});
            await page.waitForTimeout(650);
        };
        for (const [mode, steps] of [['single', 0], ['vs-com', 1], ['training', 3], ['versus', 2]]) {
            // The title controller is recreated on frame 63 after returning.
            await page.waitForTimeout(3200);
            await el('#canvas').focus();
            for (let i = 0; i < steps; ++i) await press('s');
            await press('j');
            if (mode === 'single') {
                // The Single Play tutorial accepts a skip after frame 15.
                await page.waitForTimeout(1400);
                await press('j');
            }
            await phase('fighter');
            assert.deepEqual(await page.evaluate(() => window.selection.enabled), [true, mode === 'versus']);
            await el('#mods-toggle:enabled').waitFor();
            if (mode === 'versus') break;
            await pick(441, 116);
            await pick(441, 116);
            await page.waitForFunction(() => !window.selection.enabled[0]);
            if (mode !== 'single') {
                await page.waitForFunction(() => window.selection.enabled[1]);
                await pick(497, 116);
                await shot('mod-' + mode);
                await pick(497, 116);
            }
            await phase('helper');
            await press('k');
            await phase('menu');
        }
        assert.equal(await el('#mod-dock').count(), 0);
        await page.waitForTimeout(1800);
        for (const width of [1280, 1001, 768, 641, 600, 375, 320]) {
            await page.setViewportSize({width, height:800});
            await page.waitForFunction(() => {
                const width = id => document.getElementById(id).getBoundingClientRect().width;
                return Math.abs(width('canvas') - width('viewport')) < 1;
            });
            const layout = await page.evaluate(() => {
                const rect = selector => document.querySelector(selector).getBoundingClientRect();
                const buttons = ['#mods-toggle', '#audio-toggle', '#fullscreen', '#more-toggle', '#download']
                    .map(rect).filter(box => box.width);
                return {
                    aligned: buttons.every(box => Math.abs(box.top - buttons[0].top) < 1),
                    overflow: document.documentElement.scrollWidth > innerWidth,
                    helpBelow: rect('#help').top >= rect('#viewport').bottom,
                };
            });
            assert.deepEqual(layout, {aligned:true, overflow:false, helpBelow:true}, 'Toolbar at ' + width);
            assert.equal(await el('#more-toggle').isVisible(), width <= 1000);
            assert.equal(await el('#download').isVisible(), width > 1000);
            if ([1280, 768, 375].includes(width)) await shot('toolbar-' + width);
            if (width > 1000) continue;
            const before = await el('#viewport').boundingBox();
            await tap('#more-toggle');
            assert.equal(await el('#download').isVisible(), true);
            assert.equal(await el('.repo-link').isVisible(), width > 640);
            assert.deepEqual(await el('#viewport').boundingBox(), before);
            if ([768, 375].includes(width)) await shot('toolbar-open-' + width);
            await page.keyboard.press('Escape');
            assert.equal(await el('#download').isVisible(), false);
            assert(await el('#more-toggle').evaluate(button => button === document.activeElement));
            await tap('#more-toggle');
            await tap('#audio-toggle');
            assert.equal(await el('#download').isVisible(), false);
            const volume = await el('#volume-panel').boundingBox();
            assert(volume.x >= 0 && volume.x + volume.width <= width);
            await tap('#audio-toggle');
        }
        await page.setViewportSize({width:375,height:740});
        await page.waitForTimeout(500);
        await shot('mod-selection');
        await page.setViewportSize({width:1120,height:900});
        await page.waitForTimeout(900);
        await canvasShot('mod-pair');
        await page.setViewportSize({width:844,height:390});
        await tap('#fullscreen');
        await el('#touch-pad').waitFor();
        await tap('#edge-indicator');
        await tap('#edge-indicator');
        await page.waitForFunction(() => document.getElementById('toolbar').getBoundingClientRect().bottom <= 0);
        await page.waitForTimeout(500);
        await shot('mod-select-wide');
        await page.evaluate(() => document.exitFullscreen());
        await page.setViewportSize({width:1120,height:900});
        await page.waitForTimeout(600);
        await tap('#mods-toggle');
        await tap('#mods-reset');
        await tap('#mods-apply');
        await page.waitForTimeout(600);
        await canvasShot('original');
        await tap('#mods-toggle');
        await tap('#mod-list .mod-row:last-child label');
        await tap('#mods-apply');
        await page.waitForTimeout(800);
        await canvasShot('mod-custom');
        await tap('#mods-toggle');
        const fixture = readFileSync(example);
        for (let i = 1; i <= 6; ++i) {
            const buffer = Buffer.from(fixture);
            const at = buffer.indexOf('demo.starbot');
            assert(at > 0);
            buffer.write('demo.starbo' + i, at);
            await el('#mods-file').setInputFiles({name:'custom' + i + '.bvnchar',mimeType:'application/octet-stream', buffer});
            await el('#mod-list .mod-row').nth(i + 1).waitFor();
        }
        await tap('#mod-list .mod-row:first-child label');
        await tap('#mods-apply');
        await page.waitForTimeout(700);
        await canvasShot('mod-full');
        await tap('#mods-toggle');
        await tap('#mods-reset');
        await tap('#mod-list .mod-row:first-child label');
        await tap('#mod-list .mod-row:nth-child(2) label');
        await tap('#mod-list .mod-row:last-child button');
        await tap('#mods-apply');
        await el('#mod-manager').waitFor({state:'hidden'});
        await page.setViewportSize({width:375,height:740});
        await page.waitForTimeout(800);
        await pick(441, 116);
        await page.waitForTimeout(600);
        await shot('mod-picked');
        await pick(441, 116);
        await page.waitForFunction(() => !window.selection.enabled[0]);
        await pick(497, 116);
        await page.setViewportSize({width:1120,height:900});
        await page.waitForTimeout(800);
        await canvasShot('mod-selected');
        await pick(497, 116);
        await phase('helper');
        await page.waitForTimeout(1500);
        await pick(272, 346);
        await pick(327, 346);
        await phase('map');
        await page.waitForTimeout(1400);
        await pick(184, 73);
        await pick(184, 73);
        await phase('');
        await page.waitForTimeout(2000);
        await canvasShot('mod-battle');
        assert.deepEqual(errors, []);
        console.log('WEB_MODS_OK');
    } catch (error) {
        await shot('mod-failure');
        console.error(await el('body').innerText());
        throw error;
    }
} finally {
    await browser.close();
    server.close();
}
