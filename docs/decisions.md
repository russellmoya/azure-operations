# Design decisions

| Decision | Why |
|---|---|
| One function sends every network request, GET only | "Read-only" becomes easy to test and to explain |
| No Az or Graph modules | Nothing to install in the pipeline, and no write commands within reach |
| Tokens go only to known Microsoft addresses | A wrong link in an answer cannot leak a token |
| The settings are delivered empty, with examples in comments only | An example address can really answer, and would be shown as fine |
| An empty setting stops only the checks that need it | One missing value must not hide everything else |
| Settings in a `.psd1` file | Allows comments, and PowerShell reads it as data without running it |
| One UTC schedule, 10:10 | Before 7:00 in Montreal in winter and in summer, with nothing to edit |
| Look back 24 hours, or to the last time the check ran | Monday covers the weekend, and a day when the check could not run is not lost |
| Look back further for a failure that is still open | A failure is "solved" only after a later success, not because time passed |
| Earlier items become "not verified" when their check cannot run | "Solved" must be proven |
| Pipeline failures are "attention" | A failed test build should not fail the morning run |
| This pipeline ignores its own failures | Otherwise one critical item would cause a new item the next day |
| Azure alerts and Azure service health are two checks, as are Key Vault and Entra | Each can fail or be turned off alone |

## Known limits

- If Azure DevOps is down or the schedule is off, there is no report and no
  email. **No report does not mean that all is fine.**
- Azure returns fired alerts for 30 days at most. Older ones are not shown.
- Open backup and pipeline failures are followed for 30 days at most.
- If a run stops before its report is written, for example because the settings are wrong,
  the next report has nothing to compare with and starts again.
- An app that does not answer takes up to two minutes to check. With more than ten apps down
  at once, the run could reach its limit of 30 minutes.
- Only the public Azure cloud is supported.
- Alert, incident and resource names stay in their original language.
