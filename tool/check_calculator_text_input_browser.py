"""Type in the calculator the way a computer user does: without opening an
editor first, with the clipboard, undo, history and brackets."""
import argparse
import asyncio
import json
from pathlib import Path

from playwright.async_api import async_playwright, expect

from benchmark_workflows import bootstrap, context_for, next_frames

ANDROID = ('Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
           '(KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36')

# What is typed, what the history shows for it, and its result.
CALCULATIONS = [
    ('50+10%', '50+10%', '55'),
    ('1.234,5*2', '1234.5*2', '2469'),
    ('1,234.5*2', '1234.5*2', '2469'),
    ('(7,5+1)*2', '(7.5+1)*2', '17'),
    ('(2+3', '(2+3)', '5'),
    # Refused rather than read as 1.234, or as 1.2 times 0.3.
    ('1,234*2', '1,234*2', 'Error: 1,234 is ambiguous: write 1234 or 1.234'),
    ('1.2.3', '1.2.3', 'Error: 1.2.3 is not a number: check its separators'),
]


async def last_entry(page, count):
    await page.wait_for_function('''count => {
      const raw = localStorage.getItem('flutter.crisp.history');
      return raw && JSON.parse(JSON.parse(raw)).length === count;
    }''', arg=count, timeout=30000)
    return await page.evaluate('''() => {
      const first = JSON.parse(JSON.parse(
          localStorage.getItem('flutter.crisp.history')))[0];
      return [first.e, first.r];
    }''')


async def computer(page, report):
    editor = page.get_by_role('textbox', name='Expression', exact=True)
    await expect(editor).to_be_focused()
    type_, press = page.keyboard.type, page.keyboard.press
    count = 0

    async def value(expected):
        await next_frames(page)
        await expect(editor).to_have_value(expected)

    # Closing brackets must not cost a fast typist a character.
    for text in ['((1+2)*(3+4))*2', 'sqrt((2+2)*(5-1))+max(1,(2+3))', '[1,[2,3]]']:
        for delay in [0, 40]:
            await type_(text, delay=delay)
            await value(text)
            await press('Escape')
            await value('')
    await type_('sin(')
    await value('sin()')
    await press('Backspace')
    await value('sin')
    await press('Escape')  # closes the suggestions if they are open
    await press('Control+a')
    await press('Delete')
    await value('')

    for typed, shown, result in CALCULATIONS:
        await type_(typed, delay=20)
        await press('Enter')
        count += 1
        assert await last_entry(page, count) == [shown, result], typed
        await value('')
    report['calculations'] = count

    await page.evaluate("navigator.clipboard.writeText('1.234,5')")
    await type_('1+', delay=20)
    await press('Control+v')
    await value('1+1.234,5')
    await press('Home')
    await type_('9')
    await value('91+1.234,5')
    await press('Delete')
    await value('9+1.234,5')
    await press('Control+a')
    await type_('7')
    await value('7')
    await press('Control+z')
    await expect(editor).not_to_have_value('7')
    await press('Control+a')
    await type_('8+', delay=20)
    await value('8+')
    report['editing'] = True

    await press('ArrowUp')
    await value('1.2.3')
    await press('ArrowUp')
    await value('1,234*2')
    await press('ArrowDown')
    await press('ArrowDown')
    await value('8+')
    # A key on the screen types at the cursor and leaves the keyboard here.
    await page.get_by_role('button', name='4', exact=True).first.click()
    await value('8+4')
    await type_('0')
    await value('8+40')
    await press('Enter')
    assert await last_entry(page, count + 1) == ['8+40', '48']
    report['history'] = True

    # Pressing `=` this way looks like a screen reader to Flutter, which then
    # moves the browser's focus to the button. Typing must go on regardless.
    await type_('2+2', delay=20)
    await page.get_by_role('button', name='Evaluate', exact=True).click()
    assert await last_entry(page, count + 2) == ['2+2', '4']
    await type_('30+4', delay=40)
    await value('30+4')
    await press('Enter')
    assert await last_entry(page, count + 3) == ['30+4', '34']
    report['typingAfterButton'] = True


async def bootstrap_phone(page, url):
    await page.goto(url, wait_until='domcontentloaded')
    await page.locator('canvas').first.wait_for(timeout=300000)
    # On phones Flutter tells a screen reader from a touch by where it clicks.
    await page.locator('flt-semantics-placeholder').evaluate('''element => {
      const box = element.getBoundingClientRect();
      element.dispatchEvent(new MouseEvent('click', {bubbles: true,
        clientX: box.x + box.width / 2, clientY: box.y + box.height / 2}));
    }''')
    await page.get_by_role('button', name='Evaluate', exact=True).wait_for(timeout=30000)


async def phone(page, report):
    await page.get_by_role('button', name='Edit expression', exact=True).wait_for()
    assert not await page.get_by_role('textbox', name='Expression', exact=True).count()
    report['mathField'] = True


async def check(args):
    output = Path(args.output)
    output.mkdir(parents=True, exist_ok=True)
    report = {'url': args.url, 'passed': False}
    async with async_playwright() as pw:
        browser = await pw.chromium.launch(
            args=['--no-sandbox', '--enable-unsafe-swiftshader'])
        try:
            for name, start, steps, profile in [
                ('computer', bootstrap, computer, {'viewport': {'width': 1280, 'height': 900}, 'cpu': 1}),
                ('phone', bootstrap_phone, phone, {'viewport': {'width': 390, 'height': 844}, 'cpu': 1,
                                  'has_touch': True, 'user_agent': ANDROID}),
            ]:
                context, page, errors = await context_for(browser, profile)
                item = report[name] = {}
                try:
                    await start(page, args.url)
                    await steps(page, item)
                    assert not errors, errors
                    await page.screenshot(path=str(output / f'{name}.png'))
                except Exception as error:
                    item['error'] = repr(error)
                    item['pageErrors'] = errors
                    await page.screenshot(path=str(output / f'failure-{name}.png'))
                    raise
                finally:
                    (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
                    await context.close()
            report['passed'] = True
            (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
        finally:
            await browser.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--url', default='http://127.0.0.1:8766/')
    parser.add_argument('--output', default='browser-results/calculator-text-input')
    asyncio.run(check(parser.parse_args()))
