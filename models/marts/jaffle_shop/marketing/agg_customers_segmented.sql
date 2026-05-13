with customers as (

    select * from {{ ref('dim_customers') }}

),

anchor as (

    select max(most_recent_order_date) as anchor_date from customers

),

active_customers as (

    select
        customers.customer_id,
        date_diff(anchor.anchor_date, customers.most_recent_order_date, day) as recency_days,
        customers.number_of_orders,
        customers.lifetime_value

    from customers

    cross join anchor

    where customers.number_of_orders > 0

),

scored as (

    select
        customer_id,
        recency_days,
        ntile(4) over (order by recency_days desc) as recency_score,
        ntile(4) over (order by number_of_orders) as frequency_score,
        ntile(4) over (order by lifetime_value) as monetary_score

    from active_customers

),

final as (

    select
        customers.customer_id,
        customers.first_name,
        customers.last_name,
        customers.first_order_date,
        customers.most_recent_order_date,
        customers.number_of_orders,
        customers.lifetime_value,
        scored.recency_days,
        coalesce(scored.recency_score, 0) as recency_score,
        coalesce(scored.frequency_score, 0) as frequency_score,
        coalesce(scored.monetary_score, 0) as monetary_score,
        case
            when customers.number_of_orders = 0 then 'Never Ordered'
            when scored.recency_score >= 3 and scored.frequency_score >= 3 and scored.monetary_score >= 3 then 'Champions'
            when scored.recency_score >= 3 and scored.frequency_score >= 2 then 'Loyal'
            when scored.recency_score >= 3 and scored.frequency_score = 1 then 'New Customers'
            when scored.recency_score <= 2 and scored.frequency_score >= 3 then 'At Risk'
            when scored.recency_score <= 2 and scored.frequency_score <= 2 then 'Lost'
            else 'Other'
        end as customer_segment

    from customers

    left join scored using (customer_id)

)

select * from final
