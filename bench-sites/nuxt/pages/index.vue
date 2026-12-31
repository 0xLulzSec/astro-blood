<script setup>import {ref} from 'vue';const n=ref(0);useHead({title:'Home'})</script>
<template><h1>Home</h1><button id="c" @click="n++">Count: {{n}}</button></template>
