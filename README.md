# Juan Juarez Portfolio

Public portfolio repo for Juan Juarez.

## What is in this repo

- `index.html` — main portfolio landing page
- `risk-engine/` — styled risk-engine case study page and downloadable code bundle
- `risk-engine.html` — compatibility redirect to `risk-engine/`
- `openclaw.jpg` — portfolio image asset
- `risk-engine-portfolio/` — sanitized Python + SQL proof-of-work showing a deterministic options risk policy evaluator and telemetry schema

## Why this repo is public-safe

This repo is intended for recruiter, hiring-manager, and technical-interview review.

It contains:
- static HTML/CSS portfolio pages
- sanitized Python example code
- a MySQL schema for a telemetry-first risk-engine case study

It does **not** contain:
- broker credentials
- API keys
- live account data
- infrastructure private keys
- deployment secrets
- proprietary trading execution logic beyond the sanitized case-study scope

## Local preview

### View the site locally

```bash
cd juanjuarez-portfolio-public
python3 -m http.server 8080
```

Then open:
- <http://localhost:8080/>
- <http://localhost:8080/risk-engine/>

### Run the risk-engine test suite

```bash
cd juanjuarez-portfolio-public/risk-engine-portfolio
python3 -m unittest test_evaluator.py -v
```

## Suggested GitHub repo names

- `juanjuarez-portfolio`
- `juanjuarez-risk-engine-portfolio`
- `juanjuarez-public-portfolio`

## Recommended publish flow

```bash
cd juanjuarez-portfolio-public
git init
git add .
git commit -m "Initial public portfolio release"
```

Then create a new public GitHub repo and push it.

## Notes

- The static site is flat on purpose so it can be published easily with GitHub Pages, nginx, S3 static hosting, or Netlify.
- If you later want a live repo link on the risk-engine page, add the final GitHub URL after the repo is created.


## Legacy HTML documents retained in this repo

This repository also keeps earlier standalone HTML artifacts, including:
- incident and service-request automation reports
- Nexthink and Aisera comparison pages
- implementation-guide style HTML documents

The newer portfolio homepage links into this older library so the repository keeps one public history instead of splitting it prematurely.
