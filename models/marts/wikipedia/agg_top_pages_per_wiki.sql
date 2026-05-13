with pageviews as (

    select * from {{ ref('int_pageviews_enriched') }}

),

wiki_totals as (

    select
        wiki_code,
        sum(view_count) as wiki_total_views

    from pageviews

    group by 1

),

ranked as (

    select
        pageviews.occurrence_at,
        pageviews.wiki_code,
        pageviews.base_wiki_code,
        pageviews.is_mobile,
        pageviews.page_title,
        pageviews.view_count,
        wiki_totals.wiki_total_views,
        round(safe_divide(pageviews.view_count, wiki_totals.wiki_total_views) * 100, 2) as share_of_wiki_views_pct,
        row_number() over (partition by pageviews.wiki_code order by pageviews.view_count desc) as rank_in_wiki

    from pageviews

    join wiki_totals using (wiki_code)

)

select * from ranked where rank_in_wiki <= 50
