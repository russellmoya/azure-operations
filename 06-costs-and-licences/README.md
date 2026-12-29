# Costs and licences

Every Monday morning, this task looks at the Azure costs and at the Microsoft 365 licences, and
writes one report: what costs more than usual, what nobody uses, how much it could save, and how
to do it by hand. It is read-only: it cannot create, change or delete anything. A person decides.

- [Try it now](#try-it-now)
- [What it finds](#what-it-finds)
- [How it works](#how-it-works)
- [Follow-up: from an idea to a real saving](#follow-up-from-an-idea-to-a-real-saving)
- [Use it with your own Azure](#use-it-with-your-own-azure)
- [Minimum permissions](#minimum-permissions)
- [Schedule](#schedule)
- [Risks](#risks)
- [Interview demo, 2 minutes](#interview-demo-2-minutes)
- [Limits](#limits)

## Try it now

You need PowerShell 7.4 or later. No Azure account, no sign-in, no network.

```powershell
./06-costs-and-licences/Start-CostReview.ps1 -Demo AllFine
./06-costs-and-licences/Start-CostReview.ps1 -Demo Savings
./06-costs-and-licences/Start-CostReview.ps1 -Demo CheckCannotRun
```

Add `-Language fr` for French. You can also read the reports here:
[all fine](demo/all-fine/expected.en.md), [savings](demo/savings/expected.en.md),
[a check that cannot run](demo/check-cannot-run/expected.en.md).

## What it finds

| Check | Finds | Not reported, or only a question |
|---|---|---|
| Azure costs | Budget exceeded (critical), forecast above a budget, unusual increase, for each project and service | A small change, or a charge that comes every month |
| App Service plans | A plan without an app. A plan that stays under 40 % during 30 days | A plan with short peaks, or with less than 28 days of measures |
| Unattached disks and IP addresses | A disk without a machine for 14 days. A public address that nothing uses | The disk of a stopped machine. A disk made by Kubernetes or Site Recovery is a question |
| Project tags | Resources without the project tag, on themselves or on their group | |
| Microsoft 365 licences | Not assigned, on a blocked account, or already included in a larger one | Free products, trials, your reserve, and the accounts of the exceptions group |
| Accounts without a recent sign-in | | Always a question: 60 to 89 days, 90 days or more |

A check that cannot run is **critical**, never green. The other checks continue.

## How it works

1. `Start-CostReview.ps1` reads [settings.psd1](settings.psd1) and
   [follow-up.psd1](follow-up.psd1), and gets the access tokens.
2. It runs each file of [checks/](checks/). They only use the functions of [functions/](functions/)
   and of [shared/](../shared/).
3. It writes two files in `output/`: `costs-and-licences.md`, the report, and `state.json`, used
   for the comparison of next week.

**The amounts can be checked by hand:**

- **Comparison**: this month, up to the last complete day, with the same days of last month.
  Azure costs arrive up to 3 days late, so the last 3 days are left out.
- **Forecast**: cost so far, plus the average of the last 7 days for each day left, plus the
  monthly charges that have not come yet.
- **Unusual increase**: the last 7 days cost at least 30 % and 25 CAD more than the highest of the
  5 weeks before. If the cost went up every week, they are compared with 4 weeks ago. The item stays
  open while the cost stays high.
- **Saving of a resource**: its real cost of the last 7 days, for 30 days.
- **Order**: the saving, divided by the risk and by the effort (low 1, medium 2, high 3).
- **Nothing counts twice**: each resource counts once in the total. For a licence, the report first
  keeps your reserve, then counts each licence for one reason only.
- **No invented amount**: if a cost or a price is missing, the report says "not known", and the
  total says "at least".

**No recent activity is a question, not proof.** A person can be on leave. These savings are shown,
but never added to the total.

Every network request goes through [one function](../shared/Private/Invoke-HttpGet.ps1)
that can only read (GET). A [test](tests/ReadOnly.Tests.ps1) reads all the code and fails if
any other command appears.

The report shows numbers of accounts, never a name, an address or an identifier. It says how to
find these accounts in the admin centre.

## Follow-up: from an idea to a real saving

Decisions are in [follow-up.psd1](follow-up.psd1). The report prints each line, ready to copy. Change
this file by pull request: Git keeps who decided, and when.

| State | Meaning | What the report does |
|---|---|---|
| Proposed | No line yet | Proposes it each week |
| `Accepted` | To do | Shows it, and says when it is no longer found |
| `Done` | Changed on this date | Measures the real saving after 7 complete days |
| `Confirmed` | A person checked the real saving | Adds it to the confirmed savings |
| `NoAction` | Not wanted, until `ReviewAfter` | Proposes it again after this date, or if it becomes larger |

The real saving of a resource is its cost before, minus its cost now. For licences, the number bought
must have gone down by the expected number. If something else changed it, the report says that it
cannot separate them.

## Use it with your own Azure

1. Complete [settings.psd1](settings.psd1): the subscription, the currency, the budgets, and the price of
   each licence with its date. It is delivered empty: the report never uses a price that you did not give.
2. Shared accounts and people on leave: put them in one Entra group, and give its object ID in
   `ExceptionGroupId`. Give the group a neutral name. It must not say why a person is in it.
3. Give the permissions below to the pipeline.
4. In Azure DevOps, follow [the setup guide](../docs/setup-azure-devops.md) of the daily report, with these changes:

   | Step | Here |
   |---|---|
   | 2. Service connection | `azure-costs-and-licences`, a new one. Remove the *Contributor* role in the same way |
   | 3 and 4. Permissions | Only those below |
   | 6. Settings | `06-costs-and-licences/settings.psd1` |
   | 7. Pipeline | `/06-costs-and-licences/pipeline.yml` |

On your computer, keep your values in a copy named `settings.local.psd1`: Git ignores this file. What the
report can read depends on your own rights. A check that is refused says so.

```powershell
az login
./06-costs-and-licences/Start-CostReview.ps1 -SettingsPath ./06-costs-and-licences/settings.local.psd1
```

To turn a check off, set `Enabled = $false` in the settings. The report then says so.

## Minimum permissions

| Check | Permission | Where |
|---|---|---|
| Azure costs | Costs reader, the role below | Subscription |
| App Service plans | Costs reader | Subscription |
| Unattached disks and IP addresses | Costs reader | Subscription |
| Project tags | Costs reader | Subscription |
| Microsoft 365 licences | Microsoft Graph `Organization.Read.All` and `User.Read.All`. With an exceptions group, also `GroupMember.ReadBasic.All` | Whole organisation, admin consent |
| Accounts without a recent sign-in | The same, and `AuditLog.Read.All`. Needs Microsoft Entra ID P1 or P2 | Whole organisation, admin consent |

The role *Reader* on the subscription also works, but it can read much more. This smaller one is enough:
**Subscription > Access control (IAM) > Add > Add custom role > Start from JSON**.

```json
{
  "properties": {
    "roleName": "Costs reader",
    "description": "Reads costs, App Service plans, disks, IP addresses and tags. Nothing else.",
    "assignableScopes": ["/subscriptions/YOUR-SUBSCRIPTION"],
    "permissions": [
      {
        "actions": [
          "Microsoft.Consumption/usageDetails/read",
          "Microsoft.Resources/subscriptions/resourceGroups/read",
          "Microsoft.Resources/subscriptions/resources/read",
          "Microsoft.Web/serverfarms/Read",
          "Microsoft.Web/serverfarms/sites/Read",
          "Microsoft.Compute/disks/read",
          "Microsoft.Network/publicIPAddresses/read",
          "Microsoft.Insights/Metrics/Read"
        ],
        "notActions": [],
        "dataActions": [],
        "notDataActions": []
      }
    ]
  }
}
```

`AuditLog.Read.All` can read the sign-in dates of everybody. If that is too wide for you, turn off
`InactiveAccounts`. The other checks do not need it.

## Schedule

[pipeline.yml](pipeline.yml) runs every Monday at 9:20 UTC, and by hand with **Run pipeline**. In
Montreal, this is 4:20 in winter and 5:20 in summer: always before 7:00.

If a budget is exceeded or a check cannot run, the run fails and Azure DevOps sends you an email. The
report is still on the page of the run, in the **Extensions** tab.

## Risks

The report changes nothing. The risk is in what a person does next:

- **A deleted disk or address is lost for good.** Ask the owner first.
- **Without a licence, a mailbox is deleted after 30 days.** Save the mailbox and the files first.
- **A shared mailbox can need its licence**: above 50 GB, with an archive or with a legal hold.
- **A quiet month is not a quiet year.** A smaller plan can be too small at the end of the year.
- **With a yearly commitment**, you can buy fewer licences only at the renewal. The report gives this date.
- **Sign-in dates are personal data.** The report keeps only numbers, but tell the person who is
  responsible for privacy before you turn this check on.

## Interview demo, 2 minutes

Open a terminal in this repository. Everything works without a network. The report is easier to read in
the preview of VS Code: open `06-costs-and-licences/output/demo-savings/costs-and-licences.md`, then
**Ctrl+Shift+V**.

| Time | Do | Say |
|---|---|---|
| 0:00 | `./06-costs-and-licences/Start-CostReview.ps1 -Demo Savings`, then show the conclusion | "Every Monday, I read one line: two problems, eight recommendations, and at least 562.40 CAD to save per month. *At least*, because one price is missing, and the report never invents an amount." |
| 0:20 | Show **Azure costs** and **Problems** | "At this pace, the booking project will exceed its budget. The report also says why: its logs cost 49.70 CAD in 7 days, usually 7.70 CAD." |
| 0:40 | Show the table of **Recommendations** | "They are sorted by saving, risk and effort. The plan saves the most, 186.00 CAD, but two others come first because they are easier and safer. Nothing is counted twice." |
| 1:00 | Show **Questions to ask** and **Follow-up** | "Two people have not signed in for 60 days. This is a question, not proof: they may be on leave. And when an action is done, the report measures the real saving." |
| 1:20 | `./06-costs-and-licences/Start-CostReview.ps1 -Demo CheckCannotRun` | "Here, Azure refuses to show the costs. The report does not say that all is fine. It says that it does not know." |
| 1:35 | Add the line `Remove-AzDisk` to `checks/UnattachedResources.ps1`, then run `Invoke-Pester ./06-costs-and-licences/tests/ReadOnly.Tests.ps1` | "It is read-only, and a test proves it: with this line, it turns red." |
| 1:55 | `git restore 06-costs-and-licences/checks/UnattachedResources.ps1` | "The tool proposes, and a person decides." |

## Limits

- The Azure checks have run on one small subscription only, and the Microsoft 365 checks with sample data
  only. On your first run, compare the month with the cost analysis of the Azure portal.
- The cost service that it uses is made for pay-as-you-go subscriptions. Microsoft advises another
  way for large contracts, and will retire this one, without a date yet. When it stops, the check
  becomes critical. The other way needs a storage account: see [PLAN.md](PLAN.md).
- Costs are estimated by Azure, before taxes and credits. A month can change until the 5th day of the next one.
- One subscription per run.
- It does not read the autoscale rules of a plan, and does not know if a licence comes from a group.
  The steps by hand say where to look.
- Duplicate licences are searched in [a list of known products](included-licences.psd1) only.
- It sees sign-ins, not the use of each product. A person who signs in every day may never open Visio.
