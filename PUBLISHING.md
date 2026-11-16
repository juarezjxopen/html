# Publishing Guide

## 1) Create the GitHub repo

Create a new public repository on GitHub with a name like:

- `juanjuarez-portfolio`
- `juanjuarez-public-portfolio`

## 2) Push this local repo

```bash
cd juanjuarez-portfolio-public
git remote add origin git@github.com:YOUR_GITHUB_USERNAME/YOUR_REPO_NAME.git
git push -u origin main
```

If you prefer HTTPS:

```bash
cd juanjuarez-portfolio-public
git remote add origin https://github.com/YOUR_GITHUB_USERNAME/YOUR_REPO_NAME.git
git push -u origin main
```

## 3) Optional: enable GitHub Pages

Because the static site lives at the repo root, GitHub Pages can serve it directly.

In GitHub:
- open **Settings** → **Pages**
- set **Build and deployment** to **Deploy from a branch**
- choose branch **main** and folder **/(root)**

Then the site will publish with:
- `/` → `index.html`
- `/risk-engine/` → risk-engine case study

## 4) URL structure

This repo already supports the cleaner path:

- `/risk-engine/` → primary case-study page
- `/risk-engine.html` → compatibility redirect

## 5) Before announcing it publicly

Quick final check:
- verify LinkedIn URL
- confirm you want `openclaw.jpg` public
- optionally add a LICENSE
- optionally add your final custom domain
