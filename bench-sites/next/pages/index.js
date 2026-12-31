import { useState } from 'react';
import Head from 'next/head';
export default function Home(){const[n,setN]=useState(0);return(<><Head><title>Home</title></Head><h1>Home</h1><button id="c" onClick={()=>setN(n+1)}>Count: {n}</button></>)}
