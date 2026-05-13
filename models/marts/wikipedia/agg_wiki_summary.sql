with pageviews as (

    select * from {{ ref('int_pageviews_enriched') }}

),

per_wiki as (

    select
        wiki_code,
        base_wiki_code,
        is_mobile,
        count(distinct page_title) as unique_pages,
        sum(view_count) as total_views,
        avg(view_count) as avg_views_per_page,
        max(view_count) as max_views_single_page

    from pageviews

    group by 1, 2, 3

)

select * from per_wiki
