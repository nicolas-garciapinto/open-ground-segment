{#
  Generic test: fails with every row where the expression does NOT hold.
  Use in a .yml:
    data_tests:
      - expression_is_true:
          arguments:
            expression: "published_at_utc >= epoch_utc"
#}
{% test expression_is_true(model, expression) %}
select *
from {{ model }}
where not ({{ expression }})
{% endtest %}
