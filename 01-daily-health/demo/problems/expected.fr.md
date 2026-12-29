**9 points demandent votre attention**

Rapport du 2027-01-12 05:10 (America/Toronto).
Comparé au 2027-01-11 05:10 : nouveaux : 4, toujours ouverts : 5, réglés : 1.

## Critique (3)

### Shop répond par une erreur (HTTP 503)

- État : nouveau
- Depuis : vu pour la première fois le 2027-01-12 05:10
- Impact : Les utilisateurs voient probablement une page d'erreur. Deux essais ont échoué.
- Action suggérée : Regardez les journaux de l'application et son dernier déploiement.
- [Ouvrir](https://shop.example.com/)

### Sauvegarde échouée : vm-demo-files, dans rsv-demo

- État : toujours ouvert
- Depuis : 2027-01-10 22:00
- Impact : Des données récentes seraient perdues s'il fallait restaurer maintenant.
- Action suggérée : Ouvrez la tâche pour lire l'erreur, corrigez-la, puis lancez une sauvegarde à la main.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-data/providers/Microsoft.RecoveryServices/vaults/rsv-demo)

### Un secret expire bientôt : payment-api, dans kv-demo-web (le 2027-01-16, jours restants : 4)

- État : toujours ouvert
- Depuis : 2026-12-17 12:00
- Impact : Les applications qui l'utilisent cesseront de fonctionner à cette date.
- Action suggérée : Créez une nouvelle version avant cette date, puis mettez à jour les applications.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-web/providers/Microsoft.KeyVault/vaults/kv-demo-web)

## Attention (6)

### vm-demo-files : arrêt demandé par une personne ou une automatisation

- État : nouveau
- Depuis : 2027-01-11 17:30
- Impact : Aucun si c'était prévu. Sinon, le service est arrêté.
- Action suggérée : Confirmez que c'était prévu. Sinon, redémarrez la ressource.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-data/providers/Microsoft.Compute/virtualMachines/vm-demo-files)

### Alerte active : Orders database - storage above 80 percent, sur orders (gravité 2)

- État : toujours ouvert
- Depuis : 2027-01-09 09:25
- Impact : Une limite que vous avez choisie est dépassée et n'est pas revenue à la normale.
- Action suggérée : Ouvrez l'alerte, corrigez la cause, puis fermez-la si elle ne se ferme pas seule.
- [Ouvrir](https://portal.azure.com/#view/Microsoft_Azure_Monitoring/AzureMonitoringBrowseBlade/~/alertsV2)

### Un secret expire bientôt : booking-db, dans kv-demo-web (le 2027-01-30, jours restants : 18)

- État : toujours ouvert
- Depuis : 2026-12-31 12:00
- Impact : Les applications qui l'utilisent cesseront de fonctionner à cette date.
- Action suggérée : Créez une nouvelle version avant cette date, puis mettez à jour les applications.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-web/providers/Microsoft.KeyVault/vaults/kv-demo-web)

### Un secret de l'application Entra demo-shop expire bientôt (le 2027-02-05, jours restants : 24)

- État : toujours ouvert
- Depuis : 2027-01-06 12:00
- Impact : L'application ne pourra plus se connecter avec lui après cette date.
- Action suggérée : Créez un nouvel identifiant avant cette date, ou passez à la connexion sans mot de passe.
- [Ouvrir](https://entra.microsoft.com/#view/Microsoft_AAD_RegisteredApps/ApplicationMenuBlade/~/Credentials/appId/11111111-1111-1111-1111-111111111111)

### Pipeline en échec : Shop - deploy (branche principale)

- État : nouveau
- Depuis : 2027-01-11 16:40
- Impact : Le dernier changement n'est peut-être pas testé ou déployé.
- Action suggérée : Ouvrez l'exécution, lisez la première erreur, corrigez-la, puis relancez.
- [Ouvrir](https://dev.azure.com/demo/demo/_build/results?buildId=815)

### Problème Microsoft 365 : Exchange Online. Some users receive their email late

- État : nouveau
- Depuis : 2027-01-12 02:30
- Impact : Certains utilisateurs peuvent voir des erreurs ou des lenteurs.
- Action suggérée : Lisez les détails pour savoir si vos utilisateurs sont touchés.
- [Ouvrir](https://admin.microsoft.com/#/servicehealth)

## Information (4)

### Booking API a démarré lentement, puis a répondu en 0.6 s

- Depuis : vu pour la première fois le 2027-01-12 05:10
- Impact : Le premier visiteur de la journée attend un peu.
- Action suggérée : Rien à faire. L'option « Always On » l'évite, mais peut coûter plus cher.
- [Ouvrir](https://booking.example.com/health)

### Entretien Azure : Network maintenance in Canada Central

- Prévu le : 2027-01-16 00:00
- Impact : Une courte interruption est possible pendant l'entretien.
- Action suggérée : Vérifiez la date et prévenez les utilisateurs si nécessaire.
- [Ouvrir](https://portal.azure.com/#view/Microsoft_Azure_Health/AzureHealthBrowseBlade/~/serviceIssues)

### Sauvegarde échouée, puis réussie : orders, dans rsv-demo

- Depuis : 2027-01-11 23:00
- Impact : Aucun maintenant : une sauvegarde plus récente existe.
- Action suggérée : Rien à faire, sauf si cela arrive souvent.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-data/providers/Microsoft.RecoveryServices/vaults/rsv-demo)

### Secrets et certificats sans date d'expiration dans kv-demo-web : 1

- Depuis : vu pour la première fois le 2027-01-12 05:10
- Impact : Cette vérification ne peut pas vous prévenir à leur sujet.
- Action suggérée : Ajoutez une date d'expiration à ceux qui doivent être renouvelés.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-web/providers/Microsoft.KeyVault/vaults/kv-demo-web)

## Réglé depuis le rapport précédent (1)

- Un certificat expire bientôt : shop-example-com, dans kv-demo-web (le 2027-01-29, jours restants : 18)

## Vérifications

| Vérification | Résultat |
|---|---|
| Santé des ressources | À regarder : 1 |
| Adresses des applications | À regarder : 1 |
| Alertes Azure Monitor | À regarder : 1 |
| Santé des services Azure | Rien à signaler |
| Sauvegardes | À regarder : 1 |
| Dates d'expiration Key Vault | À regarder : 2 |
| Identifiants des applications Entra | À regarder : 1 |
| Pipelines Azure DevOps | À regarder : 1 |
| Santé de Microsoft 365 | À regarder : 1 |
