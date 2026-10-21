"""Real Kestrel -> durable outbox -> SMTP -> Mailpit -> confirmation/reset.
Uses only generated accounts; never prints codes, passwords or session tokens.
"""
import json, re, secrets, sys, time, urllib.error, urllib.parse, urllib.request, uuid

base, mailbox = sys.argv[1:3]
started = time.monotonic()
email = f"smoke-{uuid.uuid4().hex}@example.invalid"
password = secrets.token_urlsafe(24)


def post(path, body):
    request = urllib.request.Request(base + '/v1/' + path, data=json.dumps(body).encode(),
                                     headers={'Content-Type': 'application/json'})
    with urllib.request.urlopen(request, timeout=20) as response:
        data = response.read()
        return json.loads(data) if data else None


def received(subject):
    for _ in range(100):
        query = urllib.parse.quote('to:' + email)
        with urllib.request.urlopen(mailbox + '/api/v1/search?query=' + query, timeout=5) as response:
            messages = json.load(response)['messages']
        for item in messages:
            if subject in item['Subject']:
                with urllib.request.urlopen(mailbox + '/api/v1/message/' + item['ID'], timeout=5) as response:
                    return json.load(response)['Text']
        time.sleep(.1)
    raise AssertionError('Expected SMTP message not received by Mailpit')


account = {'email': email, 'password': password, 'device_id': str(uuid.uuid4()),
           'device_name': 'Mailpit smoke', 'platform': 'WINDOWS'}
registration = post('auth/register', account)
assert registration['delivery_mode'] == 'smtp' and registration['verification_required']
text = received('Confirmez')
assert password not in text
code = re.search(r'Code : ([0-9]{6})', text).group(1)
post('auth/email/confirm', {'email': email, 'code': code, 'new_password': password})
pair = post('auth/login', account)
post('auth/password/reset-request', {'email': email})
text = received('Réinitialisez')
code = re.search(r'Code : ([0-9]{6})', text).group(1)
replacement = secrets.token_urlsafe(24)
post('auth/password/reset', {'email': email, 'code': code, 'new_password': replacement})
assert 'Code :' not in received('a été modifié')
try:
    post('auth/refresh', {'refresh_token': pair['refresh_token']})
    raise AssertionError('Old session accepted after reset')
except urllib.error.HTTPError as error:
    assert error.code == 401
post('auth/login', dict(account, password=replacement))
print('Kestrel/Mailpit smoke: SMTP confirmation, recovery, notice and old-session revocation passed.')
if len(sys.argv) > 3:
    with open('/proc/' + str(int(sys.argv[3])) + '/status') as status:
        rss = next(line.strip() for line in status if line.startswith('VmRSS:'))
    print(f'Local email smoke: {time.monotonic() - started:.2f} s; API observed after scenario: {rss} (not a peak/load or production budget).')
