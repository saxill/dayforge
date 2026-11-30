// Live AI news for the Dayforge brief: reads public RSS/Atom feeds and caches the result in KV.
// GET /news is public and returns no personal data.

const FEEDS = [
  { name: "The Verge", url: "https://www.theverge.com/rss/ai-artificial-intelligence/index.xml" },
  { name: "TechCrunch", url: "https://techcrunch.com/category/artificial-intelligence/feed/" },
  { name: "Hacker News", url: "https://hnrss.org/newest?q=LLM+OR+%22AI%22&points=100" },
];

const CACHE_KEY = "news:v1";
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

  const articles = items.map((item, index) => {
    const { summary, paragraphs } = fallbackArticle(item);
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
    };
  });
  return { articles, updatedAt: Date.now() };
}

export async function getNews(env) {
  const cached = await env.DAYFORGE.get(CACHE_KEY);
  if (cached) {
    try {
      return JSON.parse(cached);
    } catch {
      // fall through and rebuild
    }
  }
  const news = await buildNews(env);
  if (news.articles.length > 0) await env.DAYFORGE.put(CACHE_KEY, JSON.stringify(news), { expirationTtl: CACHE_TTL_SECONDS });
  return news;
}
