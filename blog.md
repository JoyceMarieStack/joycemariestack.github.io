---
layout: page
title: Blog
permalink: /blog/
description: >
  I analyse systems, spot patterns, and report honestly on what I find. Useful notes on making work better.
---

Figuring out work. Writing it down over on **Commune**. 

{%- for article in site.data.work_articles %}
- [{{ article.title }}]({{ article.url }}) · {{ article.date | date: "%-d %b %Y" }}
{%- endfor %}
{:.article-list}

[Read on Commune →](https://usecommune.com/n/joycestack){:.btn} [Subscribe →](https://usecommune.com/f/cb47qs){:.btn}
