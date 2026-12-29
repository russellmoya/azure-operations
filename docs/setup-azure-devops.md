# Set up the daily health report in Azure DevOps

About one hour, once. You need the Owner role on the Azure subscription, and an
administrator who can approve Microsoft Graph permissions. Nothing here needs a paid service.

## 1. Check the free build time

In Azure DevOps: **Organization settings > Parallel jobs**. A private project needs the free
Microsoft-hosted job (1,800 minutes per month; this report uses a few minutes per day). If it
is not there, link the organisation to your Azure subscription in **Billing**, or ask for it
with the form at <https://aka.ms/azpipelines-parallelism-request>. The answer can take several
business days.

## 2. Create the sign-in without a password

1. **Project settings > Service connections > New service connection > Azure Resource Manager**.
2. Choose **App registration (automatic)** and **Workload identity federation**.
3. Scope: your subscription, and one of your resource groups.
4. Name: `azure-daily-health`. The pipeline expects this exact name.
5. Do **not** select "Grant access permission to all pipelines".

There is no password to keep or renew: Azure trusts this connection only.

**Then remove the role that this step gave.** In the Azure portal, open the resource group,
then **Access control (IAM) > Role assignments**, and look for the new identity. It often gets
*Contributor*, which can change things. Remove it.

## 3. Give the read permissions

In the Azure portal, to the identity of step 2:

| Role | Where |
|---|---|
| Reader | Each resource group of the settings |
| Key Vault Reader | Each Key Vault |
| Daily health reader (below) | The subscription |

The last one is a small custom role. **Subscription > Access control (IAM) > Add > Add custom
role > Start from JSON**, with this file and your subscription number:

```json
{
  "properties": {
    "roleName": "Daily health reader",
    "description": "Reads active alerts and Azure service problems. Nothing else.",
    "assignableScopes": ["/subscriptions/YOUR-SUBSCRIPTION"],
    "permissions": [
      {
        "actions": [
          "Microsoft.AlertsManagement/alerts/read",
          "Microsoft.ResourceHealth/events/read"
        ],
        "notActions": [],
        "dataActions": [],
        "notDataActions": []
      }
    ]
  }
}
```

In **Subscription > Resource providers**, `Microsoft.ResourceHealth` and
`Microsoft.AlertsManagement` must be *Registered*.

If a Key Vault has a firewall, Microsoft-hosted agents cannot reach it, and the report will
say that this check cannot run. Either turn off `KeyVaultExpirations`, or use an agent inside
your network. Do not open the vault to everyone for a report.

## 4. Give the Microsoft Graph permissions

In the Microsoft Entra admin centre: **App registrations > All applications >** the app of
step 2 **> API permissions > Add a permission > Microsoft Graph > Application permissions**.

- `ServiceHealth.Read.All`, for Microsoft 365 health
- `Application.Read.All`, for the expiry dates of Entra apps

Then **Grant admin consent**. Without it, these two checks are critical.

## 5. Limit the token of the pipeline

**Project settings > Pipelines > Settings**: turn on "Limit job authorization scope to current
project". The report needs only the pipelines of this project.

## 6. Complete the settings

Edit [settings.psd1](../01-daily-health/settings.psd1) in a branch, and merge it by pull request.
Three values are empty and only you know them:

| Setting | Where to find it | Example |
|---|---|---|
| `SubscriptionId` | Azure portal, **Subscriptions**, column "Subscription ID" | `'11111111-2222-3333-4444-555555555555'` |
| `ResourceGroups` | Azure portal, **Resource groups**, column "Name" | `@('rg-web', 'rg-data')` |
| `Apps` | The address that your users open, one line per app | `@{ Name = 'My site'; Address = 'https://my-site.example/' }` |

`AzureDevOps` can stay empty: the pipeline knows its own project.

If you do not use something, turn its check off with `Enabled = $false`. For example, turn off
`AppAddresses` if you have no app. While a value is empty, only the checks that need it are critical.

## 7. Create the pipeline

1. **Pipelines > New pipeline > GitHub**, and choose this repository.
2. **Existing Azure Pipelines YAML file**, branch `main`, path `/01-daily-health/pipeline.yml`.
3. **Run**. Azure DevOps asks once for the permission to use `azure-daily-health`: accept.
4. Open the run, then the **Extensions** tab: the report is there.

**Messages that are normal.** Until a run has written a report, the step "Get the previous report"
shows a red error: "No builds currently exist", or that the artifact was not found. The run continues.

**If the run is red**, open the **Extensions** tab first:

- There is a report: the script works, and at least one item is critical. Read these items.
- There is no report: the script stopped too early. The reason is at the end of the step "Check
  everything and write the report".

## 8. Get the email

A scheduled run is not started by you, so do not count on the default notifications.

1. **User settings > Notifications > New subscription**.
2. Category **Build**, template **A build fails**. Limit it to this pipeline.
3. Check the address, then **Finish**.

**Test it.** Azure DevOps also sends a default email for a run that you start by hand. It would
hide a mistake in your new subscription, so turn it off first: **User settings > Notifications >
Build completes > Off**. Then put a wrong resource group name in the settings of a test branch, and
run the pipeline by hand on this branch. The run must fail and the email must arrive. Delete the branch.

## 9. Check the second day

- The report arrived before 7:00.
- It says "Compared with", followed by the date of the previous report.
- An alert that you know is active is in the report. If it is missing, look at the custom role.
