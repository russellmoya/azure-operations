**5 items need attention**

Report of 2027-01-12 08:00 (America/Toronto).
It shows the state at this moment. It changes nothing.

## Critical (3)

### E1007 can still sign in. The last day was 2027-01-11

- Seen: 2027-01-12 08:00
- Impact: A person who left still has access.
- Suggested action: Run the pipeline with "apply", or with "urgent-departure" for this person.

### E1020 can still sign in. The last day was 2027-01-08

- Seen: 2027-01-12 08:00
- Impact: A person who left still has access, and the tool may not touch this account. E1020 is an administrator.
- Suggested action: Block sign-in by hand now, in the Entra admin centre.

### E1012 is blocked, but active in the HR file

- Seen: 2027-01-12 08:00
- Impact: The tool never opens a blocked account, and gives it nothing back.
- Suggested action: Ask HR for the last day, or open the account by hand.

## Attention (2)

### E1031 starts on 2027-01-18, and 5 steps are not done

- Seen: 2027-01-12 08:00
- Impact: This person could not work on the first day.
- Suggested action: Run the pipeline with "apply".

### E1015: the groups are not those of the department Finance

- Seen: 2027-01-12 08:00
- Impact: Missing: lab-finance, lab-app-accounting. Too much: lab-app-crm, lab-sales.
- Suggested action: Run the pipeline with "apply".

## Checks

| Check | Result |
|---|---|
| Departures | To look at: 2 |
| Arrivals | To look at: 1 |
| Groups and licences | To look at: 1 |
| Accounts to look at | To look at: 1 |
