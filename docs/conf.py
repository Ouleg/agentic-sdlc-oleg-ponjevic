"""Sphinx configuration for the Mars Rover Simulator documentation."""

# -- Project information -----------------------------------------------------
project = "Mars Rover Simulator"
copyright = "2026, Oleg Ponjević"
author = "Oleg Ponjević"
release = "1.0.0"

# -- General configuration ---------------------------------------------------
extensions = [
    "sphinx_wagtail_theme",
    "myst_parser",
    "sphinx_new_tab_link",
]

new_tab_link_show_external_link_icon = True

exclude_patterns = ["_build", "Thumbs.db", ".DS_Store"]

# -- Options for HTML output -------------------------------------------------
html_theme = "sphinx_wagtail_theme"

html_theme_options = {
    "project_name": "Mars Rover Simulator",
    "github_url": "https://github.com/Ouleg/agentic-sdlc-oleg-ponjevic",
    "footer_links": "",
}

html_show_copyright = True
html_last_updated_fmt = "%b %d, %Y"
html_show_sphinx = False

# -- MyST Parser configuration -----------------------------------------------
myst_enable_extensions = [
    "colon_fence",
    "deflist",
    "tasklist",
]
# Generate anchors for headings so in-page Markdown links (#section) resolve.
myst_heading_anchors = 3

# Story bundles jump from H3 to H5 for sub-scenario headings; this is intentional.
suppress_warnings = ["myst.header"]
