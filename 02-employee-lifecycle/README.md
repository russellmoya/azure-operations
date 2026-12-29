# Employee lifecycle

The HR file says who works here. Entra ID says who has access. This task shows the difference as
a **plan**, a person approves it, and the tool does what was approved. Nothing else.

It handles arrivals, role changes and departures. It changes nothing by default.

- [Try it now](#try-it-now)
- [How it works](#how-it-works)
- [Safety](#safety)
- [The HR file](#the-hr-file)
- [Weekly comparison](#weekly-comparison)
- [Use it with your own lab](#use-it-with-your-own-lab)
- [Minimum permissions](#minimum-permissions)
- [Risks](#risks)
- [Interview demo, 2 minutes](#interview-demo-2-minutes)
- [Limits](#limits)

## Try it now

You need PowerShell 7.4 or later. No Azure account, no sign-in, no network. Every person is invented.

```powershell
./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo Week
./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo Week -Apply
./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo TooManyDepartures
./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo UrgentDeparture -Apply
./02-employee-lifecycle/Start-WeeklyComparison.ps1 -Demo
```

Add `-Language fr` for French. You can also read the reports here: [plan](demo/expected/week.en.md),
[after the approval](demo/expected/week-applied.en.md),
[too many departures](demo/expected/too-many-departures.en.md),
[urgent departure](demo/expected/urgent-departure.en.md),
[weekly comparison](demo/expected/comparison.en.md).

The tests also use only invented data:

```powershell
Invoke-Pester ./02-employee-lifecycle/tests
```

## How it works

| | What happens, in this order |
|---|---|
| **Arrival**, from 7 days before the first day | Account, department group, licence group, access groups, temporary access pass |
| **Role change** | Add the new groups, then remove the old ones |
| **Departure**, the day after the last day | Block sign-in, close all sessions, remove Azure roles and groups, list the devices, the mailbox and the files to transfer, remove the licence |
| **Urgent departure** | The same for one person, now, without the HR file. Block and sessions come first |

The licence is the last step for a reason: 30 days after it is gone, the mailbox is deleted.

A real change, in [pipeline.yml](pipeline.yml):

1. **Plan.** A connection that can only read writes the report and `plan.json`.
2. **Approval.** A person reads the report and approves in the environment `operations-approval`.
3. **Apply.** Another connection makes the plan again with fresh data. A change that was not approved
   is not made.

Because the plan is a difference, the second run has nothing left to do. If a step fails, the run is
red, and the next run continues where this one stopped.

All changes go through [one door](functions/Send-Change.ps1). It receives a step and a person, never an
address, and checks the safety rules again before each request. What is not in its list cannot happen:
it cannot delete an account or open a blocked one.

## Safety

| Rule | How |
|---|---|
| Changes nothing by default | A change needs `-Apply`, and `-WhatIf` always wins |
| Only accounts that start with `lab-` | The name, the employee number and the name of the person must agree. A doubt stops this person |
| Never an administrator | Any Entra role, active or eligible, directly or through a group. An Azure role that can give rights, or change a whole subscription |
| At most 3 departures and 10% per file | Counts accounts that are still open. Above one of the two limits, nothing is changed at all |
| Only after an approval | The script asks Azure DevOps if the environment really has an approval. If it cannot know, it stops |
| Only what was approved | The keys of the plan name the person, the account, the step and the group |
| A person missing from the file is not a departure | Only a last day is. A cut file removes nobody |
| A blocked account is never opened again | Otherwise the next file would undo an urgent departure |
| No answer means stop | An empty list of roles means "no access", not "no administrator". One exception, for a plan that can never be applied: see [Limits](#limits) |

The prefix, the two limits and the name of the environment are in
[the code](functions/Get-SafetyRule.ps1), not in the settings.

**Personal data.** Reports use employee numbers, never names. The log gives only counts and the
conclusion. The password is random, sent once, and known by nobody. The pass goes straight to a Key
Vault: it is never in a file or a log.

## The HR file

[employees.csv](employees.csv) is delivered with its header only. [The demo file](demo/employees.csv) is
a complete example.

| Column | Rule |
|---|---|
| `EmployeeId` | `E` and 4 to 15 digits, used once |
| `FirstName`, `LastName` | Not empty |
| `Department` | Written as in the settings |
| `ManagerId` | Number of the manager, or empty |
| `StartDate`, `EndDate` | `2027-01-31`. `EndDate` is the last day of work, or empty |

UTF-8, with commas. Other columns are ignored. One mistake refuses the whole file, before any change.
The error gives the line and the column, never the value.

**Never put real people in this repository.** Git keeps everything. For real data, store the file as a
*secure file* in Azure DevOps, and give its path with `-EmployeesPath`.

## Weekly comparison

Every Monday, and by hand. It only reads: this script has no option to change anything.

| Check | Critical | Attention |
|---|---|---|
| Departures | A person who left can still sign in | Blocked, but something is left |
| Arrivals | | The account, the groups or the pass are not ready |
| Groups and licences | The licence is not active | The groups are not those of the department |
| Accounts to look at | People that the tool refuses to touch | An open account that is not in the HR file |

A check that cannot run is **critical**, never green.

## Use it with your own lab

Do steps 1 to 4 **before** the first run with "apply".

1. **Groups and settings.** Create the groups in Entra ID, with names that start with `lab-`. Give the
   licence to the licence group. Complete [settings.psd1](settings.psd1). While a value is empty,
   nothing runs. You can already read a plan with your own sign-in: `az login`, then
   `./02-employee-lifecycle/Start-EmployeeLifecycle.ps1`. It changes nothing, and the vault can come later.
2. **Key Vault** for the passes, with the permission model "Azure role-based access control". Give *Key
   Vault Secrets User* only to the person who hands the pass over on the first day. In Entra ID, turn on
   *Temporary Access Pass*, and allow the number of minutes of the settings.
3. **Two service connections**, with workload identity federation, so without a password:
   `azure-employee-lifecycle-read` and `azure-employee-lifecycle-write`. On the second one, in
   **Approvals and checks**, add an *Approval* and a *Branch control* for `refs/heads/main`, and
   allow this pipeline only.
4. **Environment** `operations-approval`, with an *Approval*, the same *Branch control*, and an *Exclusive
   lock*. Approvers must not approve their own runs. Give the approval a timeout of one day: an older plan
   is refused. Give the build service the *Reader* role on this environment.
5. **Pipeline** from `/02-employee-lifecycle/pipeline.yml`. Run it with "plan" and read the report. Then
   use one invented person with "apply".

Why an approval on the connection too? A branch can change the pipeline and the script. It cannot change
the checks of a connection. This is the real lock.

## Minimum permissions

| Identity | Microsoft Graph, application permissions | Azure |
|---|---|---|
| Read | `Directory.Read.All`, `RoleEligibilitySchedule.Read.Directory`, `UserAuthMethod-TAP.Read.All` | Custom role on the subscription: `Microsoft.Authorization/roleAssignments/read` and `roleDefinitions/read` |
| Write | The same, and `User.Create`, `User.EnableDisableAccount.All`, `User.RevokeSessions.All`, `GroupMember.ReadWrite.All`, `LicenseAssignment.ReadWrite.All`, `UserAuthMethod-TAP.ReadWrite.All` | The same, and `Microsoft.Authorization/roleAssignments/delete`. On the vault: a custom role with the data action `Microsoft.KeyVault/vaults/secrets/setSecret/action`, which writes a secret but cannot read it |

`User.ReadWrite.All` would replace several lines, but it can also delete accounts. The department and the
job title are not written in the profile, because that needs a right on every profile of the company.

## Risks

| Risk | What reduces it |
|---|---|
| **The write identity is very powerful.** Microsoft Graph gives these rights on every account, not only `lab-`. Somebody who controls it could create a pass for another account | The approval and the branch control on the connection, and this pipeline only. Stronger, to study: an administrative unit that holds only the `lab-` accounts |
| A wrong HR file | The limits, the strict file, the check of the names, and a person who reads the plan |
| A person approves without reading | The first line gives the counts. The approver is not the person who started the run |
| Mailbox lost 30 days after the licence | The report gives the date and the manager, before the licence is removed |
| A session stays open for up to one hour after the block | This is how access tokens work. For a serious case, also act on the device |
| The tool cannot block somebody | The first line says **NOT BLOCKED**, and the run is red. Block by hand in the Entra admin centre |

## Interview demo, 2 minutes

Open a terminal in this repository. Everything works without a network.

| Time | Do | Say |
|---|---|---|
| 0:00 | `./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo Week` | "The HR file says how things should be, Entra ID says how they are. The difference is the plan. Nothing was changed. The tool refuses to touch an administrator, and says that a person must do it." |
| 0:35 | `./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo Week -Apply` | "This is after the approval. For a departure: block first, licence last, because the mailbox is deleted 30 days later. The same command, run again: zero changes left. The warning is there on purpose: an administrator left, the tool may not touch this account, so it asks a person." |
| 1:05 | `./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo TooManyDepartures` | "A wrong export would remove five people. The limit is three people and 10%, so nothing is changed at all, not even an arrival." |
| 1:20 | `./02-employee-lifecycle/Start-EmployeeLifecycle.ps1 -Demo UrgentDeparture -Apply` | "One person leaves now. Block and close the sessions first, everything else after. The next HR file cannot open this account again." |
| 1:40 | Show [Send-Change.ps1](functions/Send-Change.ps1) and [pipeline.yml](pipeline.yml) | "All changes go through one door that checks the rules again. The real lock is outside the code: an approval on the connection, because a branch can change a script." |

If someone asks "is it in production?": no. A plan was made on a real test tenant, reading only. Changes
were only tested with an invented tenant and a fake network.

## Limits

- It has never changed a real tenant. A plan with two arrivals was made on a real one, reading only.
  Departures, role changes, the comparison and the pipeline were tested with invented data only.
- To check first in the pipeline: that the job token can read the checks of the environment. If it
  cannot, the script changes nothing and says so.
- With your own sign-in (`az login`), Microsoft does not let the Azure CLI read eligible administrators. If
  the tenant has Entra ID P2, the plan says so, writes no `plan.json`, and can never be applied. The weekly
  comparison cannot run in this case: use the pipeline.
- Not seen: roles that a person can activate in Azure or through a group (PIM), subscriptions that are
  not in the settings, owners of a group that can hold a role, and apps given directly to a person.
- Groups with their own rule, from the local directory, or mailing lists: the report lists them, a person
  does the rest.
- No limit on the number of role changes in one file: the first line of the plan gives the count.
- A pass that a person deleted during the first two weeks is created again. If the run stops between
  Entra ID and the vault, delete the pass by hand: the next run makes a new one.
- If the name of a person changes, correct it in Entra ID by hand. Until then, this person is refused.
- With fewer than 10 people, the 10% limit stops every normal departure. Use the urgent departure.
- It never deletes an account and never transfers a mailbox or files: it gives the list.
