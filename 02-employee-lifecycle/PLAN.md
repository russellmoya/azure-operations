# Plan: employee lifecycle

Written before the code, reviewed strictly by a separate agent, then corrected. The first version is
summarised in [the review](#11-the-review). The people in every file are invented.

## 1. The idea

The HR file says how things should be. Entra ID says how they are. The tool lists the
differences, in order, and that list is the **plan**. A person approves the plan. The tool then
does what was approved, and nothing else.

Because the plan is a difference, a second run finds nothing to do.

## 2. What was asked, and where it is

| Asked | Answer |
|---|---|
| Arrival, role change, departure | One plan from the file, `Start-EmployeeLifecycle.ps1` |
| Urgent departure | The same script with `-Urgent E1005`. One person, without the file |
| Weekly comparison, report only | `Start-WeeklyComparison.ps1`. It has no option to change anything |
| `-WhatIf` is the default | Without `-Apply`, nothing changes. `-Apply -WhatIf` changes nothing either |
| Approval | `-Apply` works only in the environment `operations-approval`, after an approval |
| Only `lab-`, never an administrator, 3 people or 10% | Section 5 |
| Twice changes nothing | Section 6 |
| No password in a file or a log | Section 7 |

"Remove roles" means Azure roles. A person with an Entra role is an administrator, and is refused.

## 3. The steps, in order

**Arrival**, from 7 days before to 14 days after the first day:

1. Create the account `lab-<employee number>`. The password is random, and nobody knows it.
2. Add the department group, the licence group, then the access groups.
3. Create a temporary access pass, valid from 8:00 on the first day. It goes straight to a Key Vault.

**Role change:** add the new groups, then remove the old ones. Only the groups of the settings. The old
licence is removed only when the new one is active. The first problem stops this person before anything
is removed.

**Departure**, from the day after the last day, in the time zone of the settings:

1. Block sign-in.
2. Close all sessions.
3. Remove the Azure roles given to this person, then the groups, **except those that give a licence**.
4. List the devices to get back.
5. List the mailbox and the files to transfer: to whom, and before which date.
6. Remove the licence: the groups that give one, then licences given directly.

Removing a licence group at step 3 would start the 30 days after which the mailbox is deleted.

If a step fails, the other steps are still tried, and the run is red. The next run finishes.

**Urgent departure:** the same steps for one person. Before the block, the tool reads only what the
safety rules need. If this person is not blocked, the first line says so: "NOT BLOCKED".

## 4. A real run

1. **Plan** stage, with a connection that can only read. It writes the report and `plan.json`.
2. A person reads the report and approves in the environment `operations-approval`.
3. **Apply** stage, with another connection. It makes the plan again from fresh data and does only what
   was approved. For a departure, a new difference is left for the next plan: nobody can stop their own
   block by joining one more group. For an arrival or a role change, one difference that was not approved
   stops this person.

The weekly run contains only the comparison stage, with the read-only connection.

## 5. Safety

| # | Rule | How |
|---|---|---|
| 1 | Only accounts that start with `lab-` | Name, number and person must agree. Any doubt: refused, and reported |
| 2 | Never an administrator | Any Entra role, active or eligible, also through a group. An Azure role that can give rights, or change a whole subscription |
| 3 | At most 3 departures, and at most 10% | Counts accounts that are still open, so a departure that has started can always be finished |
| 4 | Real change only after an approval | The lock is on the service connection and on the environment, outside the code. The script also asks for the checks of the environment |
| 5 | Only approved changes | The key of a change names the person, the account, the step and the target |
| 6 | One door for all changes | It receives a step and a person, never an address. It builds the request itself |
| 7 | Never delete an account | The door cannot do it. The identity does not have the permission either |
| 8 | A person missing from the file is not a departure | Only an end date is |
| 9 | A blocked account is never opened again, and gets nothing back | Otherwise the next file would undo an urgent departure |
| 10 | If one answer is missing, nothing changes | An empty list of roles means "no access", not "no administrator" |
| 11 | The right tenant, and safe groups | A group of the settings that could make an administrator stops the run |

Rules 1 to 4 are in the code, not in the settings: changing one needs a review and a changed test.

One detail of rule 6: removing a member needs an address that ends with `/$ref`. Without it, Graph
deletes the user. The invented tenant does the same, so a mistake would fail the tests.

## 6. Running it twice

| Step | Needed only if |
|---|---|
| Create the account | Nobody has this name or this number |
| Add or remove a group, role or licence | It is missing, or still there |
| Create a pass | Around the first day, and this account never had one |
| Block sign-in | The account is open |
| Close all sessions | The account is open, or Entra ID says that the last closing is before the end of the last day |

## 7. Personal data and secrets

- The account name uses the employee number, not the name. Reports show the number only.
- The log shows only counts and the conclusion. The number of an urgent departure is visible on the page
  of the run, because a person types it there.
- Device names often hold a person's name: the report shows the system, company or private, and a short id.
- The password exists only in the request that creates the account.
- The pass exists only in the answer of Graph and in the request to Key Vault. If Key Vault
  refuses it, the tool deletes the pass, so that the next run can create one.
- With `$WhatIfPreference`, PowerShell can print whole objects, names included. The script turns it off
  after its decision, and a test proves it.

## 8. Files

```
Start-EmployeeLifecycle.ps1   plan by default, -Apply, -Urgent
Start-WeeklyComparison.ps1    report only
settings.psd1                 delivered empty: while a value is empty, nothing runs
employees.csv                 the HR file, delivered with its header only
pipeline.yml
checks/                       the four parts of the comparison
functions/                    module of this task, one function per file
text/                         en.psd1, fr.psd1
demo/                         invented tenant, two HR files, expected reports
tests/
```

The comparison and the plan use the same function. So "no difference" and "nothing to do" always
mean the same thing.

## 9. Checked, and not checked

Checked in the documentation: every address, method and permission, the `/$ref` warning, the 30 days
of the mailbox, the values of a pass, the list of checks of an environment.

Found on a real test tenant, reading only: Microsoft does not let the Azure CLI of a person read eligible
administrators. So a plan made on a computer says that they were not checked, writes no `plan.json`, and the
door stays closed. In the pipeline, and in the comparison, a missing list still stops the run.

Not checked yet:

- Whether the token of the job may read the checks of the environment. If not, nothing changes.
- How long Entra ID needs before a new account can join a group. The tool waits and tries again.
- Whether an application can create a pass for an administrator. The page shows no limit, so the README
  treats it as possible.

## 10. Outside this folder

This task cannot respect one rule of `CLAUDE.md` as it is written: "All network calls go through
`Invoke-HttpGet.ps1`, which only sends GET". Reading still does. Changes go through one new
function in this folder. These files need a change by their owner:

- `CLAUDE.md`: name this exception.
- `.github/workflows/pull-request.yml`: run the tests of this folder.
- `README.md`: the state of this task, and its tests.

## 11. The review

Verdict of the first version: "do not build yet", with 7 blockers, 17 serious points and 6 minor ones.

| Found | Decision |
|---|---|
| A branch could avoid the approval, because it was only in the pipeline and the script | Corrected. Approval and branch control on the connection. See the README |
| The HR file was not defined: a wrong department or two rows could remove an active person | Corrected. Strict format, the whole file is refused |
| Only the number linked a row to an account | Corrected. Name, number and person must agree, and the key holds the account id |
| A person could stop their own urgent block by joining a group | Corrected. Section 4 |
| The next file would undo an urgent departure | Corrected. Rule 9 |
| The limit could prevent a started departure from finishing | Corrected. Rule 3 |
| A dynamic group made a departure impossible to finish | Corrected. Such groups are listed for a person |
| `-Apply -WhatIf` could make a real change | Corrected. Decided once, in the start script |
| The door looked at the address, not at the content | Corrected. Rule 6 |
| Nobody checked the groups of the settings | Corrected. Rule 11 |
| Without Entra ID P2, the tool would never work | Corrected. The tool reads the licences first |
| A group licence can fail in silence | Corrected for role changes and in the weekly comparison |
| Sessions, time zone, old rows, two runs at once, the typed number, devices, age of the plan | Corrected |
| The proof of approval used an undocumented name | Replaced by the documented list of checks |
| Updating the profile needs a right on every account | Removed |
| The write identity can take over the tenant | Written in the risks of the README, with the protections |
| A mass role change has no limit | Not in this version. The first line of the plan gives the count |
| Roles that can be activated in Azure or through a group, owners of role groups | Not in this version. Written in the limits |
| A pass that exists in Entra ID but not in the vault | Not in this version. Written in the limits |
| A weekly reminder of the mailboxes to transfer | Not in this version. The report of each departure gives the date |

## 12. Not included

Deleting accounts, opening a blocked account, names that change, managers in Entra ID, groups or
apps that the person owns, apps given directly, local Active Directory, and real people.
