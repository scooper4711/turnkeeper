/// The JavaScript that reads and fills in paizo.com's pages. It keeps no state: each call runs one function with
/// its input and returns what it found, and `PaizoReporter` decides what happens next. Selectors are the ones
/// Stephen's browser extension (pfs-session-reporter) uses on the live form: dropdowns and checkboxes by `name`,
/// since WebObjects makes up their IDs, and the rest by `id`.
///
/// It is a Swift string, not a bundled file, so neither the Mac app's build script nor the Xcode project needs a
/// resource for it.
enum PaizoScript {
    /// The body of one call: defines the functions, then runs `fn` with the JSON in `input` and returns JSON.
    static let callBody = source + "\nreturn JSON.stringify(await TK[fn](JSON.parse(input)));"

    // swiftlint:disable line_length
    static let source = #"""
    const TK = (() => {
      const TYPE = '[name="17.2.1.3.1.1.1.15"]';
      const SCENARIO = '[name="17.2.1.3.1.1.1.17"]';
      const FLAGS = ['27.1', '27.3', '27.5', '27.7'].map(n => '[name="17.2.1.3.1.1.1.' + n + '"]');
      const ADD_ROW = '[name="17.2.1.3.1.1.1.41"]';
      const LOOKUP = '/cgi-bin/WebObjects/Store.woa/wa/PathfinderSociety/getCharacterInfo';
      const CAPTCHA = ['g-recaptcha', 'h-captcha', 'cf-turnstile', 'recaptcha/api', 'hcaptcha.com'];
      const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
      const form = () => document.querySelector('form[name="editObject"]');
      const byId = id => document.getElementById(id);
      const text = el => (el ? el.textContent : '').replace(/\s+/g, ' ').trim();
      const change = el => el.dispatchEvent(new Event('change', { bubbles: true }));
      const digits = s => (s || '').replace(/\D/g, '');
      // The form keeps warnings ready that it isn't showing, such as one styled "visibility: hidden; color: red".
      const shown = el => getComputedStyle(el).visibility !== 'hidden' && el.getClientRects().length > 0;

      // paizo.com looks names up with jQuery; jQuery.active counts the lookups still running. A change starts its
      // lookup at once; one that starts late gets 150 ms to show. The pause between calls isn't made here: every
      // function that calls paizo.com waits its turn in the app's one queue (PaizoCallQueue).
      const looking = () => !!window.jQuery && window.jQuery.active > 0;
      const idle = async () => {
        for (let waited = 0; waited < 150 && !looking(); waited += 10) await sleep(10);
        for (let waited = 0; waited < 8000 && looking(); waited += 100) await sleep(100);
      };

      const saveButton = () => [...document.querySelectorAll('input[type="submit"]')].find(b => b.value === 'Save This Session');
      const passwordField = () => document.querySelector('input[type="password"][name="zzz"], input[type="password"]');

      return {
        // What page this is, so a step never acts on a page it doesn't know.
        page() {
          const html = document.documentElement.innerHTML.toLowerCase();
          const kind = passwordField() ? 'signIn' : form() ? 'form' : 'other';
          return { kind, captcha: CAPTCHA.some(marker => html.includes(marker)), title: document.title };
        },

        // Fills in paizo.com's own sign-in form and presses its Sign In button.
        signIn({ email, password }) {
          // The password is typed on paizo.com's own https page and nowhere else. Swift checks the address too.
          const host = location.hostname.toLowerCase();
          if (location.protocol !== 'https:' || !(host === 'paizo.com' || host.endsWith('.paizo.com'))) return { pressed: false };
          const field = passwordField();
          const owner = field && field.form;
          const emailField = owner && owner.querySelector('input[name="e"], input[type="text"], input[type="email"]');
          const button = owner && [...owner.querySelectorAll('button, input[type="submit"], input[type="button"]')]
            .find(b => /sign in/i.test(b.value || b.textContent));
          if (!field || !emailField || !button) return { pressed: false };
          emailField.value = email;
          field.value = password;
          button.click();
          return { pressed: true };
        },

        // The message a refused sign-in shows, if any.
        signInMessage() {
          const field = passwordField();
          const scope = (field && field.form && field.form.parentElement) || document.body;
          const found = [...scope.querySelectorAll('[class*=error], [class*=Error], [class*=alert], [class*=warning], font[color=red], [style*="color: red"], [style*="color:red"]')]
            .filter(shown).map(text).filter(Boolean);
          return { message: (found[0] || '').slice(0, 200) };
        },

        // The Report link of the event with this ID, on My Organized Play's Coordinator tab.
        findEvent({ eventID }) {
          const links = [...document.querySelectorAll('a[href*="reportEvent"]')];
          for (const link of links) {
            const row = link.closest('tr');
            const number = row && (text(row).match(/#\s*([\d,]+)/) || [])[1];
            if (number && digits(number) === eventID) return { found: true, href: link.href, events: links.length };
          }
          return { found: false, href: '', events: links.length };
        },

        // Where the reporting form stands, and what it offers, so a step never waits for a page that won't come.
        formState() {
          const f = form();
          if (!f) return { hasForm: false, heading: '', sessionType: '', sessionTypes: [], scenario: '', rows: 0, canAddRow: false, canSave: false };
          const type = f.querySelector(TYPE), scenario = f.querySelector(SCENARIO);
          return {
            hasForm: true,
            heading: text(f.querySelector('h1')),
            sessionType: type ? type.value : '',
            sessionTypes: type ? [...type.options].map(o => o.value) : [],
            scenario: scenario && scenario.selectedIndex > 0 ? text(scenario.options[scenario.selectedIndex]) : '',
            rows: f.querySelectorAll('[id$="playerNumber"]').length,
            canAddRow: !!document.querySelector(ADD_ROW),
            canSave: !!saveButton()
          };
        },

        // Both dropdowns post the form back when changed, as the page's own onChange does.
        chooseSessionType({ value }) {
          const f = form(), type = f.querySelector(TYPE);
          type.value = value;
          f.submit();
          return { done: true };
        },

        // The scenarios whose entry contains the needle: its code and a colon, or its whole name. paizo.com
        // writes "#6-04: Title - PFS(2ed) #6-04: Title", "PFS(2ed) #8-02: Title", and lists some scenarios twice.
        matchScenario({ needle }) {
          const f = form(), scenario = f && f.querySelector(SCENARIO);
          if (!scenario) return { matches: 0, value: '', entry: '' };
          const wanted = needle.toLowerCase();
          const found = [...scenario.options].filter(o => text(o).toLowerCase().includes(wanted));
          return { matches: found.length, value: found.length === 1 ? found[0].value : '', entry: found.length === 1 ? text(found[0]) : '' };
        },

        chooseScenario({ value }) {
          const f = form(), scenario = f.querySelector(SCENARIO);
          scenario.value = value;
          f.submit();
          return { done: true };
        },

        addRow() {
          document.querySelector(ADD_ROW).click();
          return { done: true };
        },

        // The date, the checkboxes and the GM. Changing the GM's number makes paizo.com look the GM up, and the
        // name it fills in is returned. Every value is read back: one the form has no place for, or didn't keep,
        // is named and nothing more is done.
        async fillHeader({ date, flags, gmNumber, gmCharacterNumber, gmReputation }) {
          const failed = problem => ({ filled: false, problem });
          const dateField = byId('sessionDate');
          if (!dateField) return failed('the date');
          dateField.value = date;
          change(dateField);
          for (let index = 0; index < FLAGS.length; index++) {
            const box = document.querySelector(FLAGS[index]);
            if (!box) return failed('checkbox ' + 'ABCD'[index]);
            box.checked = !!flags[index];
          }
          const number = byId('gameMasterNumber'), character = byId('gameMasterCharacterNumber');
          if (!number || !character) return failed('the GM');
          character.value = gmCharacterNumber;
          number.value = gmNumber;
          change(number);
          await idle();
          const reputation = document.querySelector('[name*="35.15.5"]');
          if (gmReputation !== '' && !reputation) return failed("the GM's reputation");
          if (reputation) reputation.value = gmReputation;
          if (dateField.value !== date) return failed('the date');
          if (number.value !== gmNumber || character.value !== gmCharacterNumber) return failed('the GM');
          if (reputation && reputation.value !== gmReputation) return failed("the GM's reputation");
          return { filled: true, problem: '', gmName: (byId('gameMasterName') || {}).value || '' };
        },

        // One player's row. paizo.com fills in the character's name and faction from the two numbers; a name
        // left empty means it doesn't know the character. Rows are filled one at a time: several lookups at once
        // made the page open an alert. A box or field the report needs and the row doesn't have is named, as is a
        // value the row didn't keep. A scenario that can be replayed has no Replay box.
        async fillPlayer({ index, number, characterNumber, reputation, usesReplay, died }) {
          const failed = problem => ({ filled: false, problem, name: '' });
          const player = byId(index + 'playerNumber'), character = byId(index + 'characterNumber');
          if (!player || !character) return failed('a row');
          character.value = characterNumber;
          player.value = number;
          change(player);
          await idle();
          const row = player.closest('tr');
          const boxes = row ? [...row.querySelectorAll('input[type="checkbox"]')] : [];
          const diedBox = boxes.find(b => /\.1\.7$/.test(b.name));
          const replayBox = boxes.find(b => /\.1\.9\.1\.1$/.test(b.name));
          const prestige = byId(index + 'prestigePoints');
          if (reputation !== '' && !prestige) return failed('reputation');
          if (died && !diedBox) return failed('Died');
          if (usesReplay && !replayBox) return failed('Replay (a scenario that can be replayed has no Replay box)');
          if (prestige) prestige.value = reputation;
          if (diedBox && diedBox.checked !== !!died) { diedBox.checked = !!died; change(diedBox); }
          if (replayBox) replayBox.checked = !!usesReplay;
          if (player.value !== number || character.value !== characterNumber) return failed('the numbers');
          if (prestige && !died && prestige.value !== reputation) return failed('reputation');
          return { filled: true, problem: '', name: (byId(index + 'characterName') || {}).value || '' };
        },

        // Turnkeeper's name for a character paizo.com doesn't know, when the GM sends the report anyway.
        setName({ index, name }) {
          const field = byId(index + 'characterName');
          if (field) field.value = name;
          return { set: !!field };
        },

        save() {
          saveButton().click();
          return { done: true };
        },

        // Asks paizo.com for a character by its two numbers, as its reporting form does for a row, from the
        // signed-in page: the answer comes back as text, for Swift to read. Only ever from paizo.com's own https
        // page. An answer that takes longer than `timeout` ms is given up.
        async characterInfo({ body, timeout }) {
          const host = location.hostname.toLowerCase();
          if (location.protocol !== 'https:' || !(host === 'paizo.com' || host.endsWith('.paizo.com'))) return { failure: 'page', status: 0, text: '' };
          const stop = new AbortController();
          const timer = setTimeout(() => stop.abort(), timeout);
          try {
            const response = await fetch(LOOKUP, {
              method: 'POST', credentials: 'same-origin', signal: stop.signal, body,
              headers: { 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8', 'Accept': 'application/json, text/javascript, */*; q=0.01', 'X-Requested-With': 'XMLHttpRequest' }
            });
            return { failure: '', status: response.status, text: (await response.text()).slice(0, 2000) };
          } catch (error) {
            return { failure: error && error.name === 'AbortError' ? 'timeout' : 'network', status: 0, text: '' };
          } finally {
            clearTimeout(timer);
          }
        },

        // What paizo.com says after a save. Each player's row is followed by a small-print row with its message;
        // empty rows always read "Missing character number.", so only the first `rows` rows count.
        result({ rows }) {
          const f = form();
          if (!f) return { hasForm: false, heading: '', messages: [] };
          const messages = [];
          for (let index = 0; index < rows; index++) {
            const player = byId(index + 'playerNumber');
            const row = player && player.closest('tr');
            const note = row && row.nextElementSibling && row.nextElementSibling.querySelector('td.tiny');
            if (text(note)) messages.push('Player ' + (index + 1) + ': ' + text(note));
          }
          const flagged = [...f.querySelectorAll('[class*=error], [class*=Error], font[color=red], [style*="color: red"], [style*="color:red"]')]
            .filter(shown).map(text).filter(Boolean);
          return { hasForm: true, heading: text(f.querySelector('h1')), messages: [...new Set(messages.concat(flagged))] };
        }
      };
    })();
    """#
    // swiftlint:enable line_length
}
