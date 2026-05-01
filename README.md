# 📚 Automation Documentation Hub

A collection of static HTML documents covering IT service automation analysis, Nexthink and Aisera platform comparisons, and phased automation planning for incident and service request workflows.

---

## 🗂️ File Overview

### 🏠 Main Entry Point

| File | Description |
|------|-------------|
| `index.html` | **Automation Dashboard – Table of Contents.** The central hub linking to all documents in this collection. Start here. |

---

### 📊 Automation Metrics & ROI

| File | Description |
|------|-------------|
| `incident_phased_automation_fixed.html` | Month-by-month incident automation metrics across three phases (Quick Wins → Scale Up → Advanced), with projected ROI and business impact. |
| `incident_detailed_monthly_breakdown.html` | Detailed monthly analysis of the top 5 incident automation types with trend charts and per-category breakdowns. |
| `sr_phased_automation_fixed.html` | Service request automation metrics following the same 3-phase model, including monthly progression and ROI projections. |
| `sr_detailed_monthly_breakdown.html` | Detailed monthly analysis of the top 5 service request automation types with trend data. |

---

### 🔧 Nexthink & Aisera Platform Documentation

| File | Description |
|------|-------------|
| `nexthink_alone.html` | Executive view of what Nexthink can resolve independently — endpoint remediation, proactive issue prevention, software compliance, and incident triage acceleration — plus where it falls short without an automation layer. |
| `nexthink_aisera_executive_summary.html` | 2-minute executive pitch explaining how Nexthink (visibility) and Aisera (automation) work together. Includes a simplified operating model and business value framing. |
| `nexthink_aisera_executive_comparison_html.html` | Side-by-side executive comparison of Nexthink vs. Aisera: roles, core value, data sources, target users, and ROI drivers. Includes board-level messaging. |
| `nexthink_vs_aisera_password_reset_comparison.html` | Feature comparison matrix focused on password reset capabilities, including platform overview, user experience scenarios, implementation complexity, and cost comparison. |
| `nexthink_password_reset_guide.html` | Step-by-step implementation guide for Nexthink password reset automation — covers business case, architecture, prerequisites, and phased rollout starting with Active Directory setup. |
| `nexthink_endpoint_management_implementation.html` | Implementation guide for Nexthink endpoint management automation, including a full table of contents for configuration and deployment steps. |

---

### 🔴 Server Error Pages

| File | Description |
|------|-------------|
| `404.html` | Default nginx 404 (page not found) error page — Fedora distribution default. Customize for your site. |
| `50x.html` | Default nginx 50x (server error) error page — Fedora distribution default. Customize for your site. |

---

## 🚀 Getting Started

1. Open `index.html` in any modern browser to access the full documentation hub.
2. All files are self-contained static HTML — no build tools, dependencies, or server required.
3. For deployment, serve from any static web server (nginx, Apache, GitHub Pages, etc.).

---

## 🏗️ Tech Stack

- Pure HTML5 + CSS3 (no JavaScript frameworks)
- Responsive grid layouts
- Served via **nginx** (error pages pre-configured)

---

## 📁 Project Structure

```
html/
├── index.html                                  # Main dashboard / table of contents
├── incident_phased_automation_fixed.html       # Incident automation phases + ROI
├── incident_detailed_monthly_breakdown.html    # Incident automation monthly detail
├── sr_phased_automation_fixed.html             # SR automation phases + ROI
├── sr_detailed_monthly_breakdown.html          # SR automation monthly detail
├── nexthink_alone.html                         # What Nexthink resolves independently
├── nexthink_aisera_executive_summary.html      # Executive pitch: Nexthink + Aisera
├── nexthink_aisera_executive_comparison_html.html  # Platform comparison
├── nexthink_vs_aisera_password_reset_comparison.html  # Password reset comparison
├── nexthink_password_reset_guide.html          # Password reset implementation guide
├── nexthink_endpoint_management_implementation.html   # Endpoint mgmt guide
├── 404.html                                    # nginx 404 error page
└── 50x.html                                    # nginx 50x error page
```

---

*Prepared for executive and customer-facing IT automation discussions.*
