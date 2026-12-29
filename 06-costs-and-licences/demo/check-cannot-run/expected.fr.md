**Problèmes : 1. Recommandations : 1. Questions : 0**

Données d'exemple : tous les noms et tous les montants sont inventés.

Rapport du 2027-01-18 04:20 (America/Toronto).
Comparé au 2027-01-11 04:20 : nouveaux : 1, toujours ouverts : 1, disparus : 0.

## Problèmes (1)

### Vérification non terminée : Coûts Azure

- Niveau : critique, vu pour la première fois le 2027-01-18
- Impact : L'état de cette partie est inconnu. Un coût ou un gaspillage peut exister sans être affiché ici.
- Action suggérée : L'accès a été refusé (HTTP 403, management.azure.com). Vérifiez les autorisations du README.
- [Ouvrir](https://azure.status.microsoft/)

## Recommandations (1)

Ordre : l'économie, divisée par le risque et par l'effort (faible 1, moyen 2, élevé 3). Dans le total, chaque ressource et chaque licence ne compte qu'une fois.

| N° | Recommandation | Économie par mois | Risque | Effort |
|---:|---|---|---|---|
| 1 | Plan App Service sans application : asp-demo-old (S1) | inconnue : les coûts n'ont pas pu être lus | faible | faible |

### 1. Plan App Service sans application : asp-demo-old (S1)

- Économie par mois : inconnue : les coûts n'ont pas pu être lus
- Risque : faible. Rien ne fonctionne dessus.
- Effort : faible
- Preuve : Azure n'y compte aucune application, et la liste de ses applications est vide. Coût par jour : inconnu.
- État : proposé, vu pour la première fois le 2027-01-04
- À la main : supprimez le plan.
  1. Ouvrez le plan, puis **Applications** : la liste doit toujours être vide.
  2. Vérifiez qu'aucun code de déploiement ne recrée ce plan.
  3. **Supprimer**, puis confirmez avec le nom du plan.
- [Ouvrir](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old/providers/Microsoft.Web/serverfarms/asp-demo-old)

## Suivi

| Recommandation | État | Prévu | Mesuré par mois |
|---|---|---:|---|
| disk:rg-demo-files/disk-demo-archive | fait le 2026-12-14 | 42,00 CAD | inconnu |

Pour enregistrer une décision, copiez sa ligne dans `follow-up.psd1`, puis ouvrez une demande de tirage :

```powershell
@{ Id = 'plan-empty:rg-demo-old/asp-demo-old'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 1 }
```

## Bon à savoir

- Les licences en double sont cherchées dans une liste de produits connus seulement (liste du 2026-12-29).
- Aucun prix dans les réglages pour : VISIOCLIENT. Écrivez 0 pour une licence gratuite.
- Ce rapport voit les connexions, pas l'usage de chaque produit. Une personne qui se connecte tous les jours n'ouvre peut-être jamais Visio.

## Non vérifié cette fois (1)

- Hausse inhabituelle : booking, Log Analytics (66,50 CAD en 7 jours, d'habitude : 7,70 CAD)

## Vérifications

| Vérification | Résultat |
|---|---|
| Coûts Azure | N'a pas pu se terminer |
| Plans App Service | À regarder : 1 |
| Disques et adresses IP non utilisés | Rien à signaler |
| Étiquettes de projet | Rien à signaler |
| Licences Microsoft 365 | Rien à signaler |
| Comptes sans connexion récente | Rien à signaler |
