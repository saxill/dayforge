// Live AI news for the Dayforge brief: reads public RSS/Atom feeds and caches the result in KV.
// GET /news is public and returns no personal data.

const FEEDS = [
  { name: "The Verge", url: "https://www.theverge.com/rss/ai-artificial-intelligence/index.xml" },
  { name: "TechCrunch", url: "https://techcrunch.com/category/artificial-intelligence/feed/" },
  { name: "Hacker News", url: "https://hnrss.org/newest?q=LLM+OR+%22AI%22&points=100" },
];

const CACHE_KEY = "news:v3";
const CACHE_TTL_SECONDS = 30 * 60;
const MAX_ITEMS = 8;

const decode = (text) =>
  String(text || "")
    .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
    .replace(/&amp;/g, "&")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(Number(n)));

const stripTags = (html) => decode(decode(html).replace(/<[^>]*>/g, " ")).replace(/\s+/g, " ").trim();

const tag = (block, name) => {
  const match = block.match(new RegExp(`<${name}[^>]*>([\\s\\S]*?)</${name}>`, "i"));
  return match ? match[1] : "";
};

function parseFeed(xml, source) {
  const blocks = xml.match(/<(item|entry)[\s>][\s\S]*?<\/(item|entry)>/gi) || [];
  return blocks.slice(0, 12).map((block) => {
    const link = decode(tag(block, "link")).trim() || (block.match(/<link[^>]*href="([^"]+)"/i) || [])[1] || "";
    const published = Date.parse(decode(tag(block, "pubDate") || tag(block, "published") || tag(block, "updated"))) || 0;
    const body = stripTags(tag(block, "description") || tag(block, "summary") || tag(block, "content"));
    return { source, title: stripTags(tag(block, "title")), url: link, body: body.slice(0, 900), published };
  }).filter((item) => item.title && /^https:\/\//.test(item.url));
}

async function fetchFeed(feed) {
  try {
    const response = await fetch(feed.url, { headers: { "user-agent": "DayforgeNews/1.0" }, cf: { cacheTtl: 600 } });
    if (!response.ok) return [];
    return parseFeed(await response.text(), feed.name);
  } catch {
    return [];
  }
}

const slug = (text) => text.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 60);

function sentences(text, count) {
  const parts = text.split(/(?<=[.!?])\s+/).filter((part) => part.length > 20);
  return parts.slice(0, count);
}

function fallbackArticle(item) {
  const summary = sentences(item.body, 1)[0] || item.body.slice(0, 160) || item.title;
  const rest = sentences(item.body, 4).slice(1);
  return { summary, paragraphs: rest.length ? [rest.join(" ")] : [item.body || summary] };
}

const AI_MODEL = "@cf/meta/llama-3.3-70b-instruct-fp8-fast";
const SUMMARY_TTL_SECONDS = 3 * 24 * 60 * 60;

// Writes the summary with Cloudflare Workers AI (the `AI` binding, no API key). Results are cached per story so a
// story is only summarised once. If the binding is missing or the model fails, the feed's own text is used.
async function aiArticle(env, item, id) {
  if (!env.AI) return null;
  const cacheKey = `sum2:${id}`;
  const cached = await env.DAYFORGE.get(cacheKey);
  if (cached) {
    try { return JSON.parse(cached); } catch { /* regenerate */ }
  }
  try {
    const result = await env.AI.run(AI_MODEL, {
      messages: [
        {
          role: "system",
          content:
            "You write short, neutral news briefs. Use only the facts given. Reply with JSON only: " +
            '{"summary": "one complete sentence of 18 to 30 words that says what happened and why it matters, not a headline", "paragraphs": ["two to three sentences", "two to three sentences"]}',
        },
        { role: "user", content: `Title: ${item.title}\nSource: ${item.source}\nText: ${item.body}` },
      ],
      max_tokens: 400,
    });
    // Models answer in slightly different shapes: a string, an already-parsed object, or an OpenAI-style choices list.
    const raw = result?.response ?? result?.choices?.[0]?.message?.content ?? result?.result?.response ?? "";
    let json;
    if (raw && typeof raw === "object") {
      json = raw;
    } else {
      const text = String(raw);
      json = JSON.parse(text.slice(text.indexOf("{"), text.lastIndexOf("}") + 1));
    }
    const summary = String(json.summary || "").trim();
    const paragraphs = (Array.isArray(json.paragraphs) ? json.paragraphs : []).map((p) => String(p).trim()).filter(Boolean).slice(0, 3);
    if (summary.length < 20 || paragraphs.length === 0) return null;
    const article = { summary, paragraphs };
    await env.DAYFORGE.put(cacheKey, JSON.stringify(article), { expirationTtl: SUMMARY_TTL_SECONDS });
    return article;
  } catch {
    return null;
  }
}

export async function buildNews(env) {
  const results = await Promise.all(FEEDS.map(fetchFeed));
  const seen = new Set();
  const items = results
    .flat()
    .sort((a, b) => b.published - a.published)
    .filter((item) => {
      const key = slug(item.title);
      if (!key || seen.has(key)) return false;
      seen.add(key);
      return true;
    })
    .slice(0, MAX_ITEMS);

  const written = await Promise.all(items.map((item) => aiArticle(env, item, slug(item.title))));
  const articles = items.map((item, index) => {
    const { summary, paragraphs } = written[index] || fallbackArticle(item);
    const words = item.body.split(/\s+/).length + summary.split(/\s+/).length;
    return {
      id: slug(item.title) || `story-${index}`,
      tag: item.source,
      title: item.title,
      summary,
      paragraphs,
      minutes: Math.max(1, Math.round(words / 180)),
      url: item.url,
      publishedAt: item.published,
      summarisedByAI: Boolean(written[index]),
    };
  });
  return { articles, updatedAt: Date.now() };
}

// Stale-while-revalidate: an old copy is returned at once and rebuilt in the background, so the app never
// waits for the AI to write a fresh brief.
const FRESH_MS = CACHE_TTL_SECONDS * 1000;

export async function getNews(env, ctx) {
  let cached = null;
  const raw = await env.DAYFORGE.get(CACHE_KEY);
  if (raw) {
    try { cached = JSON.parse(raw); } catch { cached = null; }
  }
  const rebuild = async () => {
    const news = await buildNews(env);
    if (news.articles.length > 0) await env.DAYFORGE.put(CACHE_KEY, JSON.stringify(news), { expirationTtl: 24 * 60 * 60 });
    return news;
  };
  if (cached && cached.articles && cached.articles.length > 0) {
    if (Date.now() - (cached.updatedAt || 0) > FRESH_MS) {
      const job = rebuild().catch(() => {});
      if (ctx && ctx.waitUntil) ctx.waitUntil(job);
    }
    return cached;
  }
  return rebuild();
}
