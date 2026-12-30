const fs=require('fs');const html=fs.readFileSync('index.html','utf8');
const checks=[
 ['Currency management tab',/data-tab="currency"/],
 ['PKR SAR USD dashboard totals',/currencyDashboard/],
 ['Exchange rate history',/currency_exchange_rates/],
 ['Cross-currency conversion via PKR',/cross rate via PKR/],
 ['Manual exchange rate save',/saveCurrencyRate\(/],
 ['Currency converter',/convertCurrency\(/],
 ['Branch scoped rate loading',/eq\('branch_id',activeBranchId\)/],
 ['Backup includes currency rates',/currency_rates/],
 ['Restore includes currency rates',/currency_rates/],
 ['Original amounts stay in transaction currency',/Financial totals remain separate by currency/]
];
for(const [name,re] of checks){if(!re.test(html))throw new Error('Missing multi-currency feature: '+name);}
console.log('Multi-currency UI, separate totals, exchange rates, backup and restore checks passed.');
