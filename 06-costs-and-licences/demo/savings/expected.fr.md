**Problèmes : 2. Recommandations : 8. Questions : 1. Économie possible : au moins 562,40 CAD par mois**

Données d'exemple : tous les noms et tous les montants sont inventés.

Rapport du 2027-01-18 04:20 (America/Toronto).
Comparé au 2027-01-11 04:20 : nouveaux : 7, toujours ouverts : 3, disparus : 1.

## Coûts Azure

2027-01, 15 premiers jours : **654,15 CAD**. Prévision du mois : **1 403,11 CAD**. Budget : 1 500,00 CAD.
2026-12 : 1 284,71 CAD.

| Projet | Ce mois-ci | Prévision | Budget | Par jour, avant | Par jour, maintenant |
|---|---:|---:|---:|---:|---:|
| shop | 390,00 | 806,00 | 850,00 | 26,00 | 26,00 |
| booking | 87,00 | 231,00 | 120,00 | 3,00 | 5,80 |
| files | 92,25 | 190,65 | 210,00 | 7,46 | 6,15 |
| (sans projet) | 84,90 | 175,46 | aucun | 5,66 | 5,66 |

| Service | Ce mois-ci | Prévision | Par jour, avant | Par jour, maintenant |
|---|---:|---:|---:|---:|
| Azure App Service | 351,00 | 725,40 | 23,40 | 23,40 |
| SQL Database | 111,00 | 229,40 | 7,40 | 7,40 |
| Log Analytics | 58,50 | 172,10 | 1,10 | 3,90 |
| Virtual Machines | 76,50 | 158,10 | 5,10 | 5,10 |
| Storage | 52,50 | 108,50 | 4,81 | 3,50 |
| Virtual Network | 4,65 | 9,61 | 0,31 | 0,31 |

Par jour : du 2027-01-01 au 2027-01-15, comparé au 2026-12-01 au 2026-12-15. Montants en CAD, estimés par Azure avant taxes et crédits.

## Problèmes (2)

### Prévision au-dessus du budget : booking, 2027-01 (231,00 CAD pour un budget de 120,00 CAD)

- Niveau : attention, vu pour la première fois le 2027-01-18
- Impact : Au rythme des 7 derniers jours, le budget ne suffit pas pour le mois.
- Action suggérée : Cherchez ce qui a augmenté, puis agissez maintenant ou changez le budget.
- [Ouvrir](https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/costanalysis)

### Hausse inhabituelle : booking, Log Analytics (49,70 CAD en 7 jours, d'habitude : 7,70 CAD)

- Niveau : attention, vu pour la première fois le 2027-01-18
- Impact : Surtout à cause de log-demo-booking. Si cela continue, environ 180,00 CAD de plus par mois.
- Action suggérée : Ouvrez l'analyse des coûts, puis cette ressource. Si c'est le nouveau niveau normal, copiez sa ligne de la fin du rapport dans follow-up.psd1.
- [Ouvrir](https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/costanalysis)

## Recommandations (8)

Ordre : l'économie, divisée par le risque et par l'effort (faible 1, moyen 2, élevé 3). Dans le total, chaque ressource et chaque licence ne compte qu'une fois.

| N° | Recommandation | Économie par mois | Risque | Effort |
|---:|---|---|---|---|
| 1 | Licences non attribuées : 2 (Microsoft 365 E3) | 100,20 CAD | faible | faible |
| 2 | Plan App Service sans application : asp-demo-old (S1) | 87,00 CAD | faible | faible |
| 3 | Plan App Service trop grand pour sa charge : asp-demo-shop (P1v3, instances : 3) | 186,00 CAD | moyen | moyen |
| 4 | Disque sans machine : disk-demo-old (512 Go, Premium_LRS) | 78,00 CAD | élevé | faible |
| 5 | Licences sur des comptes bloqués : 2 (Microsoft 365 E3) | 100,20 CAD | élevé | moyen |
| 6 | Licences déjà comprises dans une autre : 2 (Exchange Online Plan 1) | 11,00 CAD | moyen | moyen |
| 7 | Licences non attribuées : 2 (VISIOCLIENT) | inconnue : aucun prix dans les réglages pour VISIOCLIENT | faible | faible |
| 8 | Ressources sans projet : 3, dans rg-demo-old | aucune directement | faible | faible |

### 1. Licences non attribuées : 2 (Microsoft 365 E3)

- Économie par mois : 100,20 CAD
- Risque : faible. Personne ne les utilise.
- Effort : faible
- Preuve : Achetées : 13. Attribuées : 9. Gardées en réserve : 2. Prix d'une licence : 50,10 CAD (2026-11-02).
- État : proposé, vu pour la première fois le 2027-01-18
- À la main : achetez moins de licences.
  1. Centre d'administration Microsoft 365 : **Facturation > Vos produits**, puis le produit.
  2. **Supprimer des licences**, donnez le nouveau nombre, puis **Enregistrer**.
  3. Avec un engagement d'un an, le nombre ne peut baisser qu'au renouvellement (2027-03-14) ou dans les 7 jours qui suivent.
- [Ouvrir](https://admin.microsoft.com/#/subscriptions)

### 2. Plan App Service sans application : asp-demo-old (S1)

- Économie par mois : 87,00 CAD
- Risque : faible. Rien ne fonctionne dessus.
- Effort : faible
- Preuve : Azure n'y compte aucune application, et la liste de ses applications est vide. Coût par jour : 2,90 CAD.
- État : accepté le 2027-01-11, vu pour la première fois le 2027-01-04
- À la main : supprimez le plan.
  1. Ouvrez le plan, puis **Applications** : la liste doit toujours être vide.
  2. Vérifiez qu'aucun code de déploiement ne recrée ce plan.
  3. **Supprimer**, puis confirmez avec le nom du plan.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old/providers/Microsoft.Web/serverfarms/asp-demo-old)

### 3. Plan App Service trop grand pour sa charge : asp-demo-shop (P1v3, instances : 3)

- Économie par mois : 186,00 CAD
- Risque : moyen. L'application peut être plus lente à un moment chargé que ces 30 jours n'ont pas montré. Le retour en arrière prend quelques minutes.
- Effort : moyen
- Preuve : Heure la plus chargée en 30 jours, sur une instance : 31 % de processeur et 36 % de mémoire. Minute la plus chargée : 58 % et 41 %.
- État : proposé, vu pour la première fois le 2027-01-18
- À la main : essayez un plan plus petit (nombre d'instances : 2).
  1. Ouvrez le plan, puis **Scale-out**. Si une règle fixe le nombre d'instances, changez plutôt son minimum.
  2. À un moment calme, faites le changement (nombre d'instances : 2) dans **Scale-up** ou **Scale-out**, puis enregistrez.
  3. Surveillez le temps de réponse pendant une semaine. S'il se dégrade, revenez en arrière.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-shop/providers/Microsoft.Web/serverfarms/asp-demo-shop)

### 4. Disque sans machine : disk-demo-old (512 Go, Premium_LRS)

- Économie par mois : 78,00 CAD
- Risque : élevé. Il contient peut-être la seule copie de certaines données, et un disque supprimé est perdu pour toujours.
- Effort : faible
- Preuve : Azure le montre « Unattached » depuis le 2026-10-02. Coût par jour : 2,60 CAD.
- État : proposé, vu pour la première fois le 2026-12-21
- À la main : vérifiez son contenu, puis supprimez-le.
  1. Demandez au responsable ce que contient ce disque. Son nom, ses étiquettes et sa date de création peuvent aider.
  2. En cas de doute, commencez par **Créer un instantané**. Il coûte en général moins cher que le disque.
  3. **Supprimer**. C'est définitif.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old/providers/Microsoft.Compute/disks/disk-demo-old)

### 5. Licences sur des comptes bloqués : 2 (Microsoft 365 E3)

- Économie par mois : 100,20 CAD
- Risque : élevé. Sans licence, la boîte aux lettres est supprimée pour toujours après 30 jours. Les fichiers OneDrive suivent plus tard.
- Effort : moyen
- Preuve : La connexion est bloquée sur ces comptes. Après la réserve, licences à rendre : 2. Prix d'une licence : 50,10 CAD (2026-11-02).
- État : proposé, vu pour la première fois le 2027-01-11
- À la main : sauvegardez ce qui est utile, retirez les licences, puis achetez-en moins.
  1. Trouvez les comptes : **Utilisateurs > Utilisateurs actifs > Définir des filtres > Nouveau filtre**, avec l'état de connexion et **Licence de produit attribuée**.
  2. Une boîte partagée doit rester bloquée. Elle n'a besoin d'une licence qu'au-dessus de 50 Go, avec une archive ou une conservation légale. Dans ce cas, ajoutez le compte aux exceptions.
  3. Une personne est partie : convertissez sa boîte en boîte partagée et sauvegardez ses fichiers OneDrive **avant** de retirer la licence.
  4. Retirez la licence dans **Licences et applications**. Si elle vient d'un groupe, sortez le compte du groupe.
  5. Réduisez le nombre : **Facturation > Vos produits > Supprimer des licences** (renouvellement : 2027-03-14).
- [Ouvrir](https://admin.microsoft.com/#/users)

### 6. Licences déjà comprises dans une autre : 2 (Exchange Online Plan 1)

- Économie par mois : 11,00 CAD
- Risque : moyen. La plus grande licence devrait tout couvrir, mais essayez d'abord avec un compte.
- Effort : moyen
- Preuve : Ces comptes ont aussi un produit qui la comprend (liste du 2026-12-29). Après la réserve, licences à rendre : 2. Prix d'une licence : 5,50 CAD (2026-11-02).
- État : proposé, vu pour la première fois le 2027-01-18
- À la main : retirez la plus petite licence, puis achetez-en moins.
  1. Trouvez les comptes : **Utilisateurs > Utilisateurs actifs > Définir des filtres > Nouveau filtre**, avec ce produit dans **Licence de produit attribuée**.
  2. Vérifiez que la plus grande licence est là, avec toutes ses applications activées. Puis retirez la plus petite dans **Licences et applications**.
  3. Essayez avec un compte pendant un jour avant les autres.
  4. Réduisez le nombre : **Facturation > Vos produits > Supprimer des licences** (renouvellement : 2027-06-30).
- [Ouvrir](https://admin.microsoft.com/#/users)

### 7. Licences non attribuées : 2 (VISIOCLIENT)

- Économie par mois : inconnue : aucun prix dans les réglages pour VISIOCLIENT
- Risque : faible. Personne ne les utilise.
- Effort : faible
- Preuve : Achetées : 3. Attribuées : 1. Gardées en réserve : 0. Prix d'une licence : inconnu.
- État : proposé, vu pour la première fois le 2027-01-18
- À la main : achetez moins de licences.
  1. Centre d'administration Microsoft 365 : **Facturation > Vos produits**, puis le produit.
  2. **Supprimer des licences**, donnez le nouveau nombre, puis **Enregistrer**.
  3. Avec un engagement d'un an, le nombre ne peut baisser qu'au renouvellement (2027-05-02) ou dans les 7 jours qui suivent.
- [Ouvrir](https://admin.microsoft.com/#/subscriptions)

### 8. Ressources sans projet : 3, dans rg-demo-old

- Économie par mois : aucune directement
- Risque : faible. Une étiquette ne change rien dans la ressource.
- Effort : faible
- Preuve : Ni ces ressources ni leur groupe n'ont l'étiquette « project » : asp-demo-old, disk-demo-old, pip-demo-old.
- État : proposé, vu pour la première fois le 2027-01-18
- À la main : mettez l'étiquette « project » sur le groupe de ressources.
  1. Ouvrez le groupe de ressources. Dans la vue d'ensemble, à côté des étiquettes, choisissez **Ajouter des étiquettes**.
  2. Nom : project. Valeur : le projet. Puis **Enregistrer**.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old)

## Questions à poser (1)

L'absence d'activité récente ne prouve pas que quelque chose est inutilisé. Demandez d'abord.

### 1. Cette licence est-elle encore utile ? Microsoft 365 E3, comptes sans connexion récente : 2

- Économie possible par mois, hors du total : 100,20 CAD
- Risque : moyen. La personne est peut-être en congé, ou utilise un compte sans se connecter.
- Effort : moyen
- Preuve : Aucune connexion réussie depuis 60 à 89 jours : 1. Depuis 90 jours ou plus, ou jamais : 1.
- État : proposé, vu pour la première fois le 2027-01-18
- À la main : demandez au responsable de chaque personne avant tout changement.
  1. Trouvez les comptes : centre d'administration Entra, **Utilisateurs > Ajouter un filtre > Dernière heure de connexion interactive**, avant le 2026-11-19.
  2. Demandez au responsable. En congé ou partagé : ajoutez le compte au groupe des exceptions.
  3. Si elle n'est plus utile : sauvegardez d'abord la boîte et les fichiers, comme pour un compte bloqué. Puis retirez la licence.
- [Ouvrir](https://entra.microsoft.com/#view/Microsoft_AAD_UsersAndTenants/UserManagementMenuBlade)

## Suivi

| Recommandation | État | Prévu | Mesuré par mois |
|---|---|---:|---|
| licence-unassigned:exchangestandard | économie confirmée le 2026-11-23 | 11,00 CAD | 11,00 CAD |
| disk:rg-demo-files/disk-demo-archive | fait le 2026-12-14 | 42,00 CAD | 42,00 CAD |
| plan-empty:rg-demo-old/asp-demo-old | accepté le 2027-01-11 | 87,00 CAD | - |
| address:rg-demo-old/pip-demo-old | aucune action jusqu'au 2027-07-10 | - | - |

Économies confirmées jusqu'ici : **11,00 CAD** par mois.

Pour enregistrer une décision, copiez sa ligne dans `follow-up.psd1`, puis ouvrez une demande de tirage :

```powershell
@{ Id = 'disk:rg-demo-files/disk-demo-archive'; State = 'Confirmed'; Date = '2027-01-18'; Real = 42.00 }
@{ Id = 'cost-increase:booking/log analytics'; State = 'NoAction'; Date = '2027-01-18'; Quantity = 49.70; ReviewAfter = '2027-07-17' }
@{ Id = 'plan-size:rg-demo-shop/asp-demo-shop'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 1; Before = 558.00; Saving = 186.00 }
@{ Id = 'disk:rg-demo-old/disk-demo-old'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 1; Before = 78.00; Saving = 78.00 }
@{ Id = 'tags:rg-demo-old'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 3; Saving = 0 }
@{ Id = 'licence-duplicate:exchangestandard'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 4; Saving = 11.00; Fewer = 2 }
@{ Id = 'licence-unassigned:spe_e3'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 13; Saving = 100.20; Fewer = 2 }
@{ Id = 'licence-blocked:spe_e3'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 13; Saving = 100.20; Fewer = 2 }
@{ Id = 'licence-unassigned:visioclient'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 3; Fewer = 2 }
```

## Bon à savoir

- Les licences en double sont cherchées dans une liste de produits connus seulement (liste du 2026-12-29).
- Comptes laissés de côté parce qu'ils sont dans le groupe des exceptions : 2.
- Aucun prix dans les réglages pour : VISIOCLIENT. Écrivez 0 pour une licence gratuite.
- Ce rapport voit les connexions, pas l'usage de chaque produit. Une personne qui se connecte tous les jours n'ouvre peut-être jamais Visio.

## Disparu depuis le rapport précédent (1)

- Ressources sans projet : 3, dans rg-demo-files

## Vérifications

| Vérification | Résultat |
|---|---|
| Coûts Azure | À regarder : 2 |
| Plans App Service | À regarder : 2 |
| Disques et adresses IP non utilisés | À regarder : 1 |
| Étiquettes de projet | À regarder : 1 |
| Licences Microsoft 365 | À regarder : 4 |
| Comptes sans connexion récente | À regarder : 1 |
