# Plan: costs and licences

State: reviewed by a separate agent, corrected, then built as a first useful version (MVP).

## 1. Goal

Every Monday morning, one report answers four questions:

1. Are we within the budget this month, and what changed?
2. What do we pay for without using it?
3. Which question must we ask before we can say that something is unused?
4. What happened to the earlier recommendations, and was the saving real?

It is read-only. It recommends. A person decides, and does the work by hand.

## 2. Rules that shape the design

| Rule | Consequence |
|---|---|
| Change files only in this folder | New functions live in `functions/`, loaded by a manifest. See section 9 |
| `shared/` sends GET only | The costs come from `usageDetails`, which works with GET. See section 10 |
| Never invent an amount | An amount comes from the Azure costs or from a dated price. Otherwise: "not known", and why |
| Never add up savings that overlap | One resource or one licence counts once. See section 6 |
| No recent activity is a question | In its own section, never in the total |
| No personal data | The report shows numbers of accounts, never an account |

## 3. Checks

| Check | Finds | Risk | Effort |
|---|---|---|---|
| `AzureCosts` | Budget exceeded (critical), forecast above the budget, unusual increase, billed group that the report cannot see (attention) | | |
| `AppServicePlans` | Plan without an app | Low | Low |
| | Oversized plan | Medium | Medium |
| `UnattachedResources` | Disk without a machine | High | Low |
| | Public IP address without use | Medium | Low |
| `MissingTags` | Resources without a project tag, one item per group | Low | Low |
| `Licences` | Not assigned | Low | Low |
| | On a blocked account | High | Medium |
| | Already included in another licence of the same account | Medium | Medium |
| `InactiveAccounts` | No successful sign-in for 60 or 90 days. A **question** | Medium | Medium |

High means that data can be lost for good.

## 4. Costs

- **Complete days only.** Azure costs arrive up to 72 hours late: the report stops 3 days before today.
- **Always the current month**, with its forecast, and the month before. A month that Azure can still change is
  marked "not final".
- **Comparison per day**, so that a month of 28 days compares fairly with a month of 31. This month with the same
  days of the month before. With fewer than 7 days, the month that just ended is compared instead.
- **Forecast** = cost so far + average *usage* of the last 7 days × days left + monthly charges of last month that
  have not come yet.
- **Project** = tag of the resource today. For a deleted resource, its last tag in the costs. Otherwise the tag of
  its group. Costs without a project have their own line, so the table adds up.
- **Unusual increase:** 7 days cost at least 30% and 25 more than the highest of the 5 weeks before. Or they have
  risen every week for 4 weeks by as much. The usual level is saved in `state.json`: an increase that continues stays
  open until the cost goes down, or until a person records that it is normal.

## 5. Proof

- **Saving of a resource** = its average cost per day in the last 7 complete days × 30. No cost line: "not known",
  never 0.
- **Oversized plan:** hourly measures for each instance during 28 days or more. The busiest hour stays under 40%, and
  no single minute goes above 80%. With 2 instances or more: one fewer, and the saving is known. With one: the next smaller
  size, and its price comes from the settings.
- **An empty list is not proof.** The resource groups must be visible. The lists of plans, disks and addresses are
  compared with the list of all resources, and each missing one is read alone.
- **Licences:** paid licences only, without trials. The price comes from the settings with its date.
- **Duplicates** come from a dated list of products, `included-licences.psd1`. Comparing the services misses the most
  usual cases: Office 365 E1 and E3 use different names for the same service.
- **Last activity** is the last *successful* sign-in. The other fields also count attempts, so an attack would look
  like activity.

## 6. Savings that do not overlap

- A resource is in one recommendation with a saving, and the total takes each target once.
- For each licence product: possible reduction = bought − assigned − reserve + licences freed, never below 0. The
  recommendations share this number in a fixed order: not assigned, blocked, duplicate.
- Example: bought 100, assigned 98, reserve 5, 4 blocked. One licence can be given back, not 4.
- Two currencies are never added. If one amount is not known, the total says "at least".

**Rank:** saving, divided by the risk and by the effort (1, 2 or 3 each).

## 7. Follow-up

The tool writes nowhere. Decisions are lines in `follow-up.psd1`, changed by pull request: Git keeps who and when. The report
prints each line, ready to copy.

| State | Meaning |
|---|---|
| (no line) | Proposed |
| `Accepted` | To do. Keeps the cost or the number of licences before the change |
| `Done` | Changed on this date. The report then measures |
| `Confirmed` | The real saving, checked by a person |
| `NoAction` | Not wanted, up to a quantity and until a date. After that, it is proposed again |

**Measure.** Resource: cost before, minus the cost of the last 7 complete days after the change. Licences: only if the number
went down exactly as expected. Otherwise the report says "cannot be separated", with both numbers.

## 8. Privacy

- The requests ask for no name and no email address.
- The report, the log and `state.json` hold numbers of accounts only. The steps give the filter of the admin centre
  that finds them.
- Exceptions (shared accounts, people on leave) are the members of **one Entra group**. Nothing about a person is in Git. The
  group mixes all cases and has a neutral name, so being in it says nothing.

## 9. Files

```
06-costs-and-licences/
  Start-CostReview.ps1    settings.psd1    follow-up.psd1    included-licences.psd1    pipeline.yml
  checks/       6 checks, without functions
  functions/    Costs.psd1 (manifest) and one file per function
  text/         en.psd1, fr.psd1
  demo/         settings, common data, and all-fine, savings, check-cannot-run
  tests/        read-only, amounts, checks, demo, settings, pipeline
```

## 10. Limits accepted for this version

- **Cost API.** Microsoft will retire `usageDetails` one day, without a date, and supports it for pay-as-you-go, not for a
  Microsoft Customer Agreement. The day it stops, the check is critical, never silently wrong. The alternative is a daily
  export to a storage account, that a person creates once. This is a decision for the owner.
- Automatic scaling rules are not read: the steps ask to look at them.
- The report does not say which licences come from a group: the steps explain both cases.
- A sign-in is not the use of a product. A person who signs in every day may never open Visio.
- Nothing was run against a real Azure or Microsoft 365.

## 11. What the review changed

The review found 5 blocking points and 15 others. The main corrections:

| Found | Corrected |
|---|---|
| A cost that stays high was called "solved" after two weeks | The usual level is saved, and the item stays open |
| Growth of 25% every week was never seen | Second rule: four rises in a row |
| An account identifier in the report, and people on leave in Git | Numbers only, and exceptions in an Entra group |
| "No duplicate" would be false: service names differ between editions | Dated list of products |
| The code would be refused by the read-only test | Functions loaded by a manifest |
| Blocked licences and the reserve were counted twice | One shared number per product |
| No forecast on some Mondays, and months of different lengths compared | Always the current month, and costs per day |
| 30 days of cost shown as a monthly saving, even after a change | Price of the last 7 days |
| Deleting the last disk made the check critical | Compared with the resource list of the same moment |
| One "no" hid a problem that grew later | Each decision has a quantity and an end date |
| The real saving mixed several changes | "Cannot be separated", with both numbers |
| A disk that holds the only copy of data was "medium" | High when data can be lost for good |
