# Veille CVE — bundler-audit

Surveillance des vulnérabilités des gems Ruby via le `Gemfile.lock`.

## À propos de l'outil

`bundler-audit` compare les versions verrouillées dans `Gemfile.lock` à la base [ruby-advisory-db](https://github.com/rubysec/ruby-advisory-db).

Limites :
- **lockfile seulement** — ne détecte pas l'usage réel du code vulnérable ;
- **pas le JavaScript** (Bun / npm) — autre outil requis ;
- une alerte « High » n'implique pas forcément une exposition dans cette app.

Commandes :

```bash
bin/bundler-audit                          # wrapper (met à jour la DB + check)
bundle exec bundler-audit check --update   # sans ignores du wrapper
```

## Ce qui est en place

| Élément | Statut |
|---------|--------|
| Gem `bundler-audit` (dev/test) | ✅ |
| Wrapper `bin/bundler-audit` | ✅ |
| Documentation (ce fichier) | ✅ |
| Ignores justifiés / datés | ✅ (aucun en cours) |
| Job CI GitHub Actions (schedule) | ✅ |
| Étape `bin/ci` locale | ✅ |
| Déploiement déclenché par la CI | ❌ (`kamal deploy` est manuel) |

## État initial (2026-10-03)

Audit après ajout de la gem, **avant** corrections.

| Criticité | Alertes |
|-----------|--------:|
| Critical | 0 |
| High | 22 |
| Medium | 39 |
| Low | 11 |
| Unknown | 95 |
| **Total** | **167** |
| Gems concernées | 25 |

Classification rapide (à traiter via le skill `rails-cve-remediation`) :

| Groupe | Sens | Exemples |
|--------|------|----------|
| **A** | Correctif patch / mineure dans la série | nokogiri 1.19.x, rack 3.2.x, net-imap 0.6.x, Rails 8.1.2.x, concurrent-ruby, jwt, view_component… |
| **B** | Montée majeure | puma 6 → 7, devise 4 → 5 |
| **dev/test** | Impact plus faible | addressable (capybara/launchy), rubyzip 2 → 3 (selenium) |

## État après corrections

Lot 1 (2026-10-03) : mises à jour bornées patch/mineure. Specs : 183 exemples, 0 échec.

Lot 2 : montées majeures High. Puma borné `~> 7.2, >= 7.2.1` (pas de glissement vers 8). Rubyzip est une gem directe du groupe par défaut (`>= 3.4.0, < 4`), utilisée par `ImageProcessor` ; Selenium ne la fournit pas en production. Specs : 183 exemples, 0 échec. Smoke : `GET /up` → 200 avec Puma 7.2.1.

| Criticité | Avant | Après lot 1 | Après lot 2 |
|-----------|------:|------------:|------------:|
| Critical | 0 | 0 | 0 |
| High | 22 | 3 | 0 |
| Medium | 39 | 7 | 7 |
| Low | 11 | 1 | 1 |
| Unknown | 95 | 23 | 23 |
| **Total** | **167** | **34** | **31** |

Montées lot 1 : nokogiri 1.19.0 → 1.19.4, rack 3.2.4 → 3.2.7, net-imap 0.6.2 → 0.6.7, websocket-driver 0.8.0 → 0.8.2, concurrent-ruby 1.3.6 → 1.3.8, erb 6.0.1 → 6.0.7, jwt 3.1.2 → 3.3.0, view_component 4.4.0 → 4.15.0, addressable 2.8.8 → 2.9.0.

Montées lot 2 : puma 6.6.1 → 7.2.1, rubyzip 2.4.1 → 3.7.0.

Plus aucune alerte High.

Lot 3 (2026-10-04) : correctifs restants dans la série. Rails borné `~> 8.1, >= 8.1.3.1` (résolu en 8.1.4). Specs : 183 exemples, 0 échec. Smoke : `Rails.version` → 8.1.4.

Montées lot 3 : rails 8.1.2 → 8.1.4, action_text-trix 2.1.16 → 2.1.19, bcrypt 3.1.21 → 3.1.22, crass 1.0.6 → 1.0.7, json 2.18.1 → 2.21.2, loofah 2.25.0 → 2.25.2, mail 2.9.0 → 2.9.1, msgpack 1.8.0 → 1.8.5, rack-session 2.1.1 → 2.1.2.

Lot 4 (2026-10-28) : net-ssh 7.3.2 → 7.3.8 (patch, contrainte Kamal `~> 7.3`). Sept avis GHSA : injection dans ProxyCommand, épuisement mémoire pré-auth, accès à l'agent SSH via le port forwarding, contournement de l'authentification par certificat d'hôte. Specs : 183 exemples, 0 échec. Smoke : `kamal version` → 2.11.0, gem chargée en 7.3.8.

Lot 5 (2026-11-01) : les trois ignores sortent par montée de gems. Devise 4.9.4 → 5.0.4 (Gemfile `~> 5.0, >= 5.0.4`) corrige CVE-2026-32700 et CVE-2026-40295. `devise-jwt` 0.13.0 et `devise-two-factor` 6.4.0 acceptent Devise `< 6`. `rails-html-sanitizer` 1.6.2 → 1.7.1 corrige CVE-2026-73648 : la contrainte Action View `~> 1.6` autorise 1.7.x (`< 2.0`), elle ne bloquait pas le correctif. `Devise::TestHelpers`, retiré en Devise 5, n'était inclus que pour les specs helper qui ne l'utilisent pas.

`bin/bundler-audit` est vert, sans ignore.

## Plan de mise en place

1. ✅ Ajouter la gem + wrapper + doc (branche `feat/bundler-audit`)
2. ✅ Corriger Critical/High (lots 1 et 2) — 0 alerte High restante
3. ✅ Traiter Medium/Low/Unknown (lot 3) et ignores datés pour Devise 5 et le sanitizer
4. ✅ Workflow GitHub [`.github/workflows/security.yml`](../.github/workflows/security.yml)

## Workflow GitHub

Fichier : `.github/workflows/security.yml`.

| Déclencheur | Quand | Jobs |
|-------------|-------|------|
| `push` sur `main` | à chaque push | bundler-audit, bun audit, Brakeman, RuboCop |
| `pull_request` | à chaque PR | bundler-audit, bun audit, Brakeman, RuboCop |
| `schedule` | jeudi 08:00 UTC (10:00 Paris en heure d'été, 09:00 en heure d'hiver) | bundler-audit et bun audit |
| `workflow_dispatch` | Actions → Security → Run workflow | les quatre jobs |

Le cron ne déploie pas : il n'existe pas de workflow de déploiement. `kamal deploy` reste une commande lancée à la main.

Un échec du cron notifie l'auteur du dernier commit sur `main`. Le passage planifié est chaque jeudi à 08:00 UTC, ou plus tôt via Run workflow.

## Paquets JS — bun audit

`bin/bun-audit` est l'équivalent de `bin/bundler-audit` pour les paquets JS de `bun.lock` (trix, dompurify, turbo…). Il est lancé par `bin/ci` et par le job `bun-audit` du workflow.

- Pas de base locale : `bun audit` interroge le registre npm (GitHub Advisory Database), il faut le réseau.
- Il lit `bun.lock` seul. Le job CI lance d'abord `bun install --frozen-lockfile` : il échoue si `bun.lock` n'est plus en phase avec `package.json`.
- Corriger : `bun audit fix` (monte dans les plages de `package.json`). Éviter `bun audit fix --latest`, qui peut changer de version majeure.
- Ignorer : ajouter le GHSA dans `IGNORED` de `bin/bun-audit`, avec la même justification datée que pour les gems.

Corrections du 2026-12-22 : trix 2.1.15 → 2.1.21, dompurify 3.3.1 → 3.5.0, @hotwired/turbo-rails 8.0.20 → 8.0.23 (28 alertes → 0).

## Procédure en cas d'alerte

1. Lancer `bin/bundler-audit` et `bin/bun-audit` (ou lire la CI).
2. Classer : correctif patch ? majeure ? bloqué ? exposition réelle dans l'app ?
3. Corriger (update borné) **ou** ignorer dans `bin/bundler-audit` / `bin/bun-audit` avec justification + date de revue.
4. Mettre à jour ce document (tableau après corrections).
5. Ne jamais ignorer une CVE sans vérifier l'exposition dans **ce** codebase.
